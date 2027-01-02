(*
  Tiny Hexer - docking of the tool windows
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ tool windows dock at the edges of the mdi workspace, like in visual studio:
  side by side, one below the other, nested, or as tabs. each side of the main
  window has a zone; a zone keeps a tree of splits and leaves, a leaf shows
  its windows in a pane (caption, menu, close, tabs). a floating tool window
  is dragged onto guide marks to dock it; the caption of a pane is dragged out
  to float it again. the pin in the caption hides the window into a strip at the
  edge, the pin beside the tabs all windows of the pane; from there they slide
  out over the workspace (auto hide). }
unit THDocking;

{$MODE DELPHI}

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Menus, ExtCtrls, LCLType,
  THAccessible;

type
  TDockSide = (dsLeft, dsTop, dsRight, dsBottom);
  TDockDrop = (ddNone, ddEdgeLeft, ddEdgeTop, ddEdgeRight, ddEdgeBottom,
    ddLeft, ddTop, ddRight, ddBottom, ddTab);
  { the getter of a tool window (creates it on the first call) }
  TDockGetForm = procedure(var f: TForm) of object;
  { the stored floating place of a window that was never shown (docked by the
    layout at the start); False keeps its designed place }
  TDockStoredFloat = function(f: TForm; out R: TRect): Boolean of object;

  TRectArray = array of TRect;
  TDoubleArray = array of Double;
  TIntArray = array of Integer;

  TTHDockZone = class;
  TTHDockPane = class;
  TDockItem = class;

  { a node of the layout of a zone: a split (Children) or a leaf (Items) }
  TTHDockNode = class
  public
    Parent: TTHDockNode;
    Children: TList;
    Horizontal: Boolean;   // split: the children lie side by side
    Weight: Double;        // share in the parent split
    Items: TList;          // leaf: TDockItem, more than one as tabs
    Active: Integer;       // leaf: the tab in front
    Pane: TTHDockPane;     // leaf: its control
    Bounds: TRect;         // the last layout, in zone coordinates
    constructor Create(ALeaf: Boolean);
    destructor Destroy; override;
    function IsLeaf: Boolean;
    { a leaf with an open window, a split with such a leaf }
    function IsOpen: Boolean;
  end;

  // where an open tool window is
  TDockPlace = (dpFloating, dpDocked, dpAutoHide);

  { a tool window that may dock }
  TDockItem = class
  public
    Key: string;
    GetForm: TDockGetForm;
    Form: TForm;
    Leaf: TTHDockNode;     // nil: floating
    FloatRect: TRect;
    FloatBorder: TFormBorderStyle;
    FloatStyle: TFormStyle;
    // auto hide: the window lies in a strip at the edge, its pane slides out
    AutoPane: TTHDockPane; // nil: not hidden
    AutoLeaf: TTHDockNode; // the leaf of that pane (in no zone)
    AutoSide: TDockSide;
    AutoSize: Integer;     // width (left/right) or height of the slid out pane
    AutoGroup: Integer;    // hidden together: the tabs of the slid out pane
    AutoSized: Boolean;    // AutoSize was changed since it was hidden
    { its place among the docked windows (it is still in Items there), kept free
      like the one of a closed window; nil: only the side is known }
    Home: TTHDockNode;
  end;

  TTHDockManager = class;

  { the caption, tabs and client of a leaf }
  TTHDockPane = class(TCustomControl)
  private
    FManager: TTHDockManager;
    FLeaf: TTHDockNode;
    FLastW, FLastH: Integer; // size of the last arrangement
    FAuto: Boolean;        // the pane of an auto hidden window
    FDownPos: TPoint;
    FArmed: Boolean;       // pressed on the caption, a drag floats the window
    FHotButton: Integer;
    FTabRects: array of TRect;
    FOpenItems: TList;
    FTabItems: TList;
    procedure MenuClick(Sender: TObject);
    { the open windows of the leaf }
    function OpenItems: TList;
    { those with a tab: of an auto hidden one all that were hidden with it. more
      than one: the pane has the tabs }
    function TabItems: TList;
    function ButtonName(Index: Integer): string;
    procedure PressButton(Index: Integer);
    procedure PressTab(Index: Integer);
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
    function AccCount: Integer;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
    procedure CMHintShow(var Message: TCMHintShow); message CM_HINTSHOW;
    procedure DblClick; override;
    function ButtonAt(X, Y: Integer): Integer;
    function ButtonRect(Index: Integer): TRect;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { the window in front, or nil }
    function ActiveItem: TDockItem;
    procedure ArrangeForms;
    function ClientArea: TRect;
  end;

  TDockGap = record
    Split: TTHDockNode;
    Index: Integer;        // between Children[Index] and the next open one
    Next: Integer;
    R: TRect;
  end;

  { one side of the main window }
  TTHDockZone = class(TCustomControl)
  private
    FManager: TTHDockManager;
    FSide: TDockSide;
    FLastW, FLastH: Integer; // size of the last layout
    FSize: Integer;        // as wanted; less is shown when there is no room
    FRoot: TTHDockNode;
    FGaps: array of TDockGap;
    FDrag: Integer;        // -2 none, -1 the grip, else a gap
    FDragPos: Integer;
    { the parts of a split in R: its open children, and Also, as if it was open;
      Hidden: those of auto hidden windows too. the shares are those of the
      layout, at least MIN_PANE each }
    procedure SplitParts(N, Also: TTHDockNode; Hidden: Boolean; const R: TRect; Parts: TList;
      out Rects: TRectArray; out Shares: TDoubleArray);
    procedure LayoutNode(N: TTHDockNode; const R: TRect);
    { where Leaf would be if it was open, in a zone with the area R }
    function RectOf(Leaf: TTHDockNode; const R: TRect; Hidden: Boolean = False): TRect;
    { where a window of Leaf slides out, in a zone with the area R: over its pane,
      without one over the open pane it hung beside. never over more of them }
    function CoverRect(Leaf: TTHDockNode; const R: TRect): TRect;
    function GripRect: TRect;
    function GapAt(X, Y: Integer): Integer;
    procedure SetSize(Value: Integer);
    function GetExtent: Integer;
    procedure SetExtent(Value: Integer);
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent; ASide: TDockSide); reintroduce;
    destructor Destroy; override;
    procedure Layout;
    property Side: TDockSide read FSide;
    property Size: Integer read FSize write SetSize;
    { the shown width (left/right) or height; the outer edge keeps its place }
    property Extent: Integer read GetExtent write SetExtent;
    property Root: TTHDockNode read FRoot write FRoot;
  end;

  { tells the manager when a tool window is freed (at the end of the program
    before the main window) }
  TTHDockNotifier = class(TComponent)
  private
    FManager: TTHDockManager;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

  { the tabs of the auto hidden windows of a side }
  TTHDockStrip = class(TCustomControl)
  private
    FManager: TTHDockManager;
    FSide: TDockSide;
    FTabs: array of record
      Item: TDockItem;
      R: TRect;
    end;
    FHot: TDockItem;
    FHotSince: QWord;
    function TabAt(X, Y: Integer): TDockItem;
    { places the tabs: those of one place are a block beside it }
    procedure Arrange;
    procedure PressTab(It: TDockItem);
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
    function AccCount: Integer;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
  public
    constructor Create(AOwner: TComponent; AManager: TTHDockManager; ASide: TDockSide); reintroduce;
    { the open auto hidden windows of the side }
    function Items: TList;
    { the tab of a window, or an empty rectangle }
    function TabRect(It: TDockItem): TRect;
    property Side: TDockSide read FSide;
  end;

  { the edge of a slid out pane, to size it }
  TTHDockFlyGrip = class(TCustomControl)
  private
    FManager: TTHDockManager;
    FDown: Boolean;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent; AManager: TTHDockManager); reintroduce;
  end;

  TTHDockManager = class
  private
    FNotifier: TTHDockNotifier;
    FHost: TForm;
    FTopBelow: TControl;   // the top zone lies above it (the tab bar)
    FBottomAbove: TControl;// the bottom zone lies above it (the status bar)
    FZones: array[TDockSide] of TTHDockZone;
    FItems: TList;
    FOnStoredFloat: TDockStoredFloat;
    FUpdating: Integer;
    FMoving: Integer;
    FLocked: Boolean;      // the main window paints not (BeginChange)
    FRestoring: Boolean;   // LoadLayout until RestoreDone: shown windows keep the saved tabs
    FLayoutRead: Boolean;  // LoadLayout has run once
    // dragging a floating window
    FDragForm: TForm;
    FDragStart: TRect;     // where the floating window was before the drag
    FDrop: TDockDrop;
    FDropLeaf: TTHDockNode;
    FCrossLeaf: TTHDockNode;
    FMarks: array[TDockDrop] of HWND;
    FPreview: HWND;
    // auto hide
    FStrips: array[TDockSide] of TTHDockStrip;
    FGrip: TTHDockFlyGrip;
    FFly: TDockItem;       // the auto hidden window slid out
    FFlyFocus: Boolean;    // it had the focus
    FFlyLeft: QWord;       // since then the mouse is away from it
    FTimer: TTimer;
    FNextGroup: Integer;
    FArmQueued: Boolean;
    procedure ArmAuto(P: TTHDockPane);
    procedure QueueArm;
    procedure AsyncArm(Data: PtrInt);
    procedure MakeAuto(Item: TDockItem; Side: TDockSide; Size, Group: Integer);
    procedure ClearAuto(Item: TDockItem);
    procedure UpdateStrips;
    { the width or height the zones of the sides A and B may share }
    function ZoneRoom(A, B: TDockSide): Integer;
    procedure FitZones;
    procedure WatchHost;
    procedure PlaceFly;
    procedure FlyTimer(Sender: TObject);
    procedure AsyncPin(Data: PtrInt);
    procedure AsyncPinGroup(Data: PtrInt);
    { All: with the other windows of its pane, or those hidden with it }
    procedure HideItem(Item: TDockItem; All: Boolean);
    procedure PinItem(Item: TDockItem; All: Boolean);
    procedure AsyncFlyFocus(Data: PtrInt);
    procedure GiveRoom(N: TTHDockNode);
    function ZoneOf(N: TTHDockNode): TTHDockZone;
    procedure ReplaceNode(Old, New: TTHDockNode);
    procedure RemoveNode(N: TTHDockNode);
    procedure Attach(Item: TDockItem; Leaf: TTHDockNode);
    procedure Detach(Item: TDockItem);
    // gives up the place of an auto hidden window
    procedure DropHome(Item: TDockItem);
    procedure LeaveLeaf(Item: TDockItem; Leaf: TTHDockNode);
    { where the window slides out; Hidden: where it was docked, together with all
      other auto hidden ones }
    function HomeRect(Item: TDockItem; const Area: TRect; Hidden: Boolean = False): TRect;
    procedure InsertAtEdge(Side: TDockSide; Leaf: TTHDockNode; Form: TForm);
    procedure SplitLeaf(Target, Leaf: TTHDockNode; Drop: TDockDrop);
    function DockArea: TRect;
    function LeafAt(const P: TPoint): TTHDockNode;
    procedure ShowMark(D: TDockDrop; X, Y: Integer);
    procedure HideMark(D: TDockDrop);
    procedure HideGuides;
    function DropRect(D: TDockDrop): TRect;
    procedure AsyncFloat(Data: PtrInt);
    procedure AsyncDragOut(Data: PtrInt);
    function NodeText(N: TTHDockNode): string;
    { the item of a key (compared exactly), or nil }
    function FindKey(const Key: string): TDockItem;
    function NewItem(const Key: string): TDockItem;
    { the auto hidden windows hidden together with Item (Item too), in the order
      of their tabs }
    procedure GroupOf(Item: TDockItem; L: TList);
  public
    constructor Create;
    destructor Destroy; override;
    { the main window; the top zone lies above ATopBelow, the bottom zone
      above ABottomAbove }
    procedure Install(AHost: TForm; ATopBelow, ABottomAbove: TControl);
    { a key registered again keeps its first registration }
    procedure RegisterForm(const Key: string; GetForm: TDockGetForm);
    // it may be registered again
    procedure UnregisterForm(const Key: string);
    function ItemOf(F: TForm): TDockItem;
    function IsDocked(F: TForm): Boolean;
    function CanDock(F: TForm): Boolean;
    // Side: of a docked or auto hidden one
    function PlaceOf(F: TForm; out Side: TDockSide): TDockPlace;
    { the user can see F: no other tab lies over it, an auto hidden one is
      slid out. another floating window may cover it }
    function IsShown(F: TForm): Boolean;
    { a window is hidden and shown again only to move it (into a pane, out
      of it): it stays open, its OnHide and OnShow do not belong to that }
    function Moving: Boolean;
    { from the floating window: it is moved (WM_MOVING), the move ended }
    procedure DragMove(F: TForm);
    procedure DragEnd(F: TForm);
    procedure DockForm(F: TForm; Drop: TDockDrop; Target: TTHDockNode);
    procedure FloatForm(F: TForm; const R: TRect);
    { a pane's window floats, under the mouse, and is moved on with it }
    procedure DragOut(Item: TDockItem);
    procedure FormVisibleChanged(F: TForm);
    { the title of F is in the caption and the tabs of its pane }
    procedure TitleChanged(F: TForm);
    { shows F where the user sees it: an auto hidden one slides out, a tab and
      a floating one come to the front, also when Visible is True already }
    procedure ShowForm(F: TForm);
    procedure Relayout;
    function SaveLayout: string;
    procedure LoadLayout(const S: string);
    { the whole arrangement: SaveLayout, '#' and the open windows, a floating one
      with its place: key;key:left,top,right,bottom }
    function SaveWindows: string;
    { sets it while the program runs. all other windows are closed, those that
      stay open only move (no OnHide, no OnShow). unknown keys are left out,
      places outside of the screens are moved onto them.
      False: S is none, nothing was changed }
    function LoadWindows(const S: string): Boolean;
    { the saved layout is not read yet: a window shown now would appear
      floating first and be docked a moment later }
    function LayoutPending: Boolean;
    { after LoadLayout and showing the windows: the saved tabs in front }
    procedure RestoreDone;
    { before the main window goes: the docked windows leave their panes }
    procedure ReleaseAll;
    { a tool window is being freed (TTHDockNotifier) }
    procedure FormFreed(F: TForm);
    { auto hide: a docked window goes into a strip at its edge; pinned back, it
      goes to its place again, also between the other tabs }
    procedure AutoHide(F: TForm);
    procedure PinBack(F: TForm);
    { the same with all windows of its pane, and all hidden together with it }
    procedure AutoHideGroup(F: TForm);
    procedure PinGroup(F: TForm);
    { the tab of an auto hidden window, client coordinates of the main window }
    function StripRect(F: TForm): TRect;
    function IsAutoHidden(F: TForm): Boolean;
    { an auto hidden window slides out (with the focus) or back }
    procedure ShowFly(F: TForm; Focus: Boolean);
    procedure HideFly;
    { the auto hidden window slid out, or nil }
    function FlyForm: TForm;
    { the rectangle of the slid out pane and its grip, client coordinates of
      the main window }
    function FlyRect(Item: TDockItem): TRect;
    { the dock commands in the system menu of a floating window }
    procedure AddSysMenu(F: TForm);
    function SysCommand(F: TForm; Cmd: WPARAM): Boolean;
    procedure ThemeChanged;
    { the width or height the workspace still has for the zone at Side }
    function FreeRoom(Side: TDockSide): Integer;
    { the mdi workspace takes the room the zones leave }
    procedure UpdateMdi;
    { the main window paints once after a change of the docks }
    procedure BeginChange;
    procedure EndChange;
    property Host: TForm read FHost;
    { asked when a hidden floating window is docked: where it floats later }
    property OnStoredFloat: TDockStoredFloat read FOnStoredFloat write FOnStoredFloat;
  end;

function ToolDock: TTHDockManager;

{ geometry of a side }
const
  DOCK_ALIGN: array[TDockSide] of TAlign = (alLeft, alTop, alRight, alBottom);
  { the letter of a side in the layout text }
  DOCK_SIDE_CHAR: array[TDockSide] of Char = ('L', 'T', 'R', 'B');

{ the size of the side is a width (left, right), else a height }
function SideIsWidth(S: TDockSide): Boolean;
{ the side lies before the workspace (left, top): it grows with the mouse }
function SideIsFirst(S: TDockSide): Boolean;
{ the width or height of R, as the size of the side }
function SideLen(S: TDockSide; const R: TRect): Integer;
{ the part of R at its edge towards the workspace, T thick }
function InnerEdge(S: TDockSide; const R: TRect; T: Integer): TRect;
{ R without that part }
function WithoutInnerEdge(S: TDockSide; const R: TRect; T: Integer): TRect;
{ the part of R at the outer edge of the side, Len long }
function OuterPart(S: TDockSide; const R: TRect; Len: Integer): TRect;
{ the distance of P from the outer edge of R }
function DistFromOuter(S: TDockSide; const R: TRect; const P: TPoint): Integer;
{ A, not over Bar at the outer edge of the side }
function ClipOuter(S: TDockSide; const A, Bar: TRect): TRect;
{ the side of a drop at an edge or into a half of a pane; only for those
  eight drops, not for ddNone or ddTab }
function DropSide(D: TDockDrop): TDockSide;
{ the starts of blocks with the lengths Len between First and Last, each as near
  as possible to Want (ascending), Space between them. without enough room they
  start at First and go over Last }
function PlaceBlocks(const Want, Len: TIntArray; First, Last, Space: Integer): TIntArray;

resourcestring
  SDockFloat = 'Float';
  SDockLeft = 'Dock left';
  SDockTop = 'Dock top';
  SDockRight = 'Dock right';
  SDockBottom = 'Dock bottom';
  SDockClose = 'Close';
  SDockAutoHide = 'Auto hide';
  SDockPin = 'Dock';
  SDockAutoHideGroup = 'Auto hide group';
  SDockPinGroup = 'Dock group';
  SDockMenu = 'Window menu';

implementation

uses
  THCallbacks,
  CommCtrl, Win32Int, THThemeCore, THMenuPainter, THGdi, THGdiColors;

const
  CAP_H = 24;
  TAB_H = 24;
  BTN_W = 28;
  GAP = 5;
  GRIP = 5;
  MIN_PANE = 48;
  MARK = 36;
  BTN_NONE = 0;
  BTN_MENU = 1;
  BTN_PIN = 2;
  BTN_CLOSE = 3;
  BTN_GROUP = 4;           // the pin beside the tabs
  STRIP_W = 24;
  MIN_FLY = 120;
  // the dock commands in the system menu (below $F000, multiples of 16)
  SC_DOCKLEFT = $E010;
  SC_DOCKTOP = $E020;
  SC_DOCKRIGHT = $E030;
  SC_DOCKBOTTOM = $E040;
  GUIDE_CLASS = 'THDockGuide';

var
  GManager: TTHDockManager = nil;

var
  GuideRegistered: Boolean = False;

function ToolDock: TTHDockManager;
begin
  if GManager = nil then
    GManager := TTHDockManager.Create;
  Result := GManager;
end;

{ ---------- geometry of a side ---------- }

function SideIsWidth(S: TDockSide): Boolean;
begin
  Result := S in [dsLeft, dsRight];
end;

function SideIsFirst(S: TDockSide): Boolean;
begin
  Result := S in [dsLeft, dsTop];
end;

function SideLen(S: TDockSide; const R: TRect): Integer;
begin
  if SideIsWidth(S) then
    Result := R.Right - R.Left
  else
    Result := R.Bottom - R.Top;
end;

function InnerEdge(S: TDockSide; const R: TRect; T: Integer): TRect;
begin
  case S of
    dsLeft: Result := Rect(R.Right - T, R.Top, R.Right, R.Bottom);
    dsTop: Result := Rect(R.Left, R.Bottom - T, R.Right, R.Bottom);
    dsRight: Result := Rect(R.Left, R.Top, R.Left + T, R.Bottom);
  else
    Result := Rect(R.Left, R.Top, R.Right, R.Top + T);
  end;
end;

function WithoutInnerEdge(S: TDockSide; const R: TRect; T: Integer): TRect;
begin
  Result := R;
  case S of
    dsLeft: Dec(Result.Right, T);
    dsTop: Dec(Result.Bottom, T);
    dsRight: Inc(Result.Left, T);
    dsBottom: Inc(Result.Top, T);
  end;
end;

function OuterPart(S: TDockSide; const R: TRect; Len: Integer): TRect;
begin
  case S of
    dsLeft: Result := Rect(R.Left, R.Top, R.Left + Len, R.Bottom);
    dsTop: Result := Rect(R.Left, R.Top, R.Right, R.Top + Len);
    dsRight: Result := Rect(R.Right - Len, R.Top, R.Right, R.Bottom);
  else
    Result := Rect(R.Left, R.Bottom - Len, R.Right, R.Bottom);
  end;
end;

function DistFromOuter(S: TDockSide; const R: TRect; const P: TPoint): Integer;
begin
  case S of
    dsLeft: Result := P.X - R.Left;
    dsTop: Result := P.Y - R.Top;
    dsRight: Result := R.Right - P.X;
  else
    Result := R.Bottom - P.Y;
  end;
end;

function ClipOuter(S: TDockSide; const A, Bar: TRect): TRect;
begin
  Result := A;
  case S of
    dsLeft:
      if Result.Left < Bar.Right then
        Result.Left := Bar.Right;
    dsTop:
      if Result.Top < Bar.Bottom then
        Result.Top := Bar.Bottom;
    dsRight:
      if Result.Right > Bar.Left then
        Result.Right := Bar.Left;
    dsBottom:
      if Result.Bottom > Bar.Top then
        Result.Bottom := Bar.Top;
  end;
end;

function DropSide(D: TDockDrop): TDockSide;
begin
  Assert(D in [ddEdgeLeft..ddBottom], 'DropSide: no side');
  case D of
    ddEdgeTop, ddTop: Result := dsTop;
    ddEdgeRight, ddRight: Result := dsRight;
    ddEdgeBottom, ddBottom: Result := dsBottom;
  else
    Result := dsLeft;
  end;
end;

function PlaceBlocks(const Want, Len: TIntArray; First, Last, Space: Integer): TIntArray;
var
  i, P: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Want));
  P := First;
  for i := 0 to High(Want) do
  begin
    Result[i] := Max(Want[i], P);
    P := Result[i] + Len[i] + Space;
  end;
  // back from the end
  P := Last;
  for i := High(Want) downto 0 do
  begin
    Result[i] := Min(Result[i], P - Len[i]);
    P := Result[i] - Space;
  end;
  P := First;
  for i := 0 to High(Want) do
  begin
    Result[i] := Max(Result[i], P);
    P := Result[i] + Len[i] + Space;
  end;
end;

{ an item with its window shown }
function ItemShown(It: TDockItem): Boolean;
begin
  Result := Assigned(It.Form) and It.Form.Visible;
end;

{ shown in this leaf: an auto hidden one is in the leaf of its own pane, and
  still in Items at its place }
function ShownIn(It: TDockItem; Leaf: TTHDockNode): Boolean;
begin
  Result := ItemShown(It) and ((It.AutoPane = nil) or (It.AutoLeaf = Leaf));
end;

{ N is the place of auto hidden windows that are open }
function HidesOpen(N: TTHDockNode): Boolean;
var
  i: Integer;
begin
  Result := False;
  if N.IsLeaf then
  begin
    for i := 0 to N.Items.Count - 1 do
      if (TDockItem(N.Items[i]).Home = N) and ItemShown(TDockItem(N.Items[i])) then
        Exit(True);
  end
  else
    for i := 0 to N.Children.Count - 1 do
      if HidesOpen(TTHDockNode(N.Children[i])) then
        Exit(True);
end;

{ ---------- guide windows ---------- }

{ the symbol of a mark: a small window frame, the part where the window goes
  in the accent colour }
procedure PaintMark(DC: HDC; D: TDockDrop; Hot: Boolean);
var
  R, B, F: TRect;
begin
  R := Rect(0, 0, MARK, MARK);
  if Hot then
    FillColor(DC, R, THTheme.SubHot)
  else
    FillColor(DC, R, THTheme.Window);
  FrameColor(DC, R, THTheme.Line);
  B := Rect(8, 8, MARK - 8, MARK - 8);
  FrameColor(DC, B, THTheme.Text);
  if D in [ddEdgeLeft..ddBottom] then
    F := OuterPart(DropSide(D), B, 8)
  else
    F := Rect(B.Left + 3, B.Top + 3, B.Right - 3, B.Bottom - 3);
  FillColor(DC, F, THTheme.AccFill);
  // the edge marks: the window goes to the outer edge, a line marks it
  case D of
    ddEdgeLeft: FillColor(DC, Rect(3, 8, 5, MARK - 8), THTheme.AccFill);
    ddEdgeRight: FillColor(DC, Rect(MARK - 5, 8, MARK - 3, MARK - 8), THTheme.AccFill);
    ddEdgeTop: FillColor(DC, Rect(8, 3, MARK - 8, 5), THTheme.AccFill);
    ddEdgeBottom: FillColor(DC, Rect(8, MARK - 5, MARK - 8, MARK - 3), THTheme.AccFill);
  end;
end;

function GuideWndProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM): LRESULT; stdcall;
var
  PS: Windows.TPaintStruct;
  DC: HDC;
  R: TRect;
  Data: PtrInt;
begin
  try
    case Msg of
      WM_NCHITTEST:
        Exit(HTTRANSPARENT);
      WM_ERASEBKGND:
        Exit(1);
      WM_PAINT:
        begin
          DC := BeginPaint(Wnd, PS);
          Data := GetWindowLongPtr(Wnd, GWLP_USERDATA);
          if Data = 0 then
          begin
            // the preview of the place
            GetClientRect(Wnd, R);
            FillColor(DC, R, THTheme.AccFill);
            FrameColor(DC, R, THTheme.AccDown);
          end
          else
            PaintMark(DC, TDockDrop(Data and $FF), Data and $100 <> 0);
          EndPaint(Wnd, PS);
          Exit(0);
        end;
    end;
    Result := DefWindowProcW(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function CreateGuide(const R: TRect; Alpha: Byte; Data: PtrInt): HWND;
var
  WC: Windows.TWndClassW;
begin
  if not GuideRegistered then
  begin
    FillChar(WC, SizeOf(WC), 0);
    WC.lpfnWndProc := @GuideWndProc;
    WC.hInstance := HInstance;
    WC.hCursor := LoadCursor(0, IDC_ARROW);
    WC.lpszClassName := GUIDE_CLASS;
    Windows.RegisterClassW(WC);
    GuideRegistered := True;
  end;
  Result := CreateWindowExW(WS_EX_LAYERED or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE or
    WS_EX_TOPMOST or WS_EX_TRANSPARENT, GUIDE_CLASS, '', WS_POPUP,
    R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top, 0, 0, HInstance, nil);
  if Result <> 0 then
  begin
    SetWindowLongPtr(Result, GWLP_USERDATA, Data);
    // painted while still transparent: no white first frame
    SetLayeredWindowAttributes(Result, 0, 0, LWA_ALPHA);
    ShowWindow(Result, SW_SHOWNOACTIVATE);
    UpdateWindow(Result);
    SetLayeredWindowAttributes(Result, 0, Alpha, LWA_ALPHA);
  end;
end;

{ the guide to a new place, without a white frame between }
procedure MoveGuide(Wnd: HWND; const R: TRect; Alpha: Byte);
begin
  SetLayeredWindowAttributes(Wnd, 0, 0, LWA_ALPHA);
  SetWindowPos(Wnd, HWND_TOPMOST, R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top,
    SWP_NOACTIVATE or SWP_SHOWWINDOW);
  InvalidateRect(Wnd, nil, False);
  UpdateWindow(Wnd);
  SetLayeredWindowAttributes(Wnd, 0, Alpha, LWA_ALPHA);
end;

{ ---------- TTHDockNode ---------- }

constructor TTHDockNode.Create(ALeaf: Boolean);
begin
  inherited Create;
  Weight := 1;
  if ALeaf then
    Items := TList.Create
  else
    Children := TList.Create;
end;

destructor TTHDockNode.Destroy;
begin
  Children.Free;
  Items.Free;
  inherited;
end;

function TTHDockNode.IsLeaf: Boolean;
begin
  Result := Items <> nil;
end;

function TTHDockNode.IsOpen: Boolean;
var
  i: Integer;
begin
  Result := False;
  if IsLeaf then
  begin
    for i := 0 to Items.Count - 1 do
      if ShownIn(TDockItem(Items[i]), Self) then
        Exit(True);
  end
  else
    for i := 0 to Children.Count - 1 do
      if TTHDockNode(Children[i]).IsOpen then
        Exit(True);
end;

{ ---------- TTHDockPane ---------- }

constructor TTHDockPane.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csAcceptsControls, csOpaque];
  Color := THTheme.Window;
  FOpenItems := TList.Create;
  FTabItems := TList.Create;
  ShowHint := True;
end;

destructor TTHDockPane.Destroy;
begin
  FTabItems.Free;
  FOpenItems.Free;
  inherited;
end;

function TTHDockPane.OpenItems: TList;
var
  i: Integer;
begin
  FOpenItems.Clear;
  if Assigned(FLeaf) then
    for i := 0 to FLeaf.Items.Count - 1 do
      if ShownIn(TDockItem(FLeaf.Items[i]), FLeaf) then
        FOpenItems.Add(FLeaf.Items[i]);
  Result := FOpenItems;
end;

function TTHDockPane.TabItems: TList;
var
  i: Integer;
begin
  Result := FTabItems;
  Result.Assign(OpenItems);
  if not FAuto or (Result.Count = 0) then
    Exit;
  FManager.GroupOf(TDockItem(Result[0]), Result);
  for i := Result.Count - 1 downto 0 do
    if not ItemShown(TDockItem(Result[i])) then
      Result.Delete(i);
end;

function TTHDockPane.ActiveItem: TDockItem;
var
  L: TList;
begin
  Result := nil;
  if FLeaf = nil then
    Exit;
  L := OpenItems;
  if L.Count = 0 then
    Exit;
  if (FLeaf.Active >= 0) and (FLeaf.Active < FLeaf.Items.Count) and
    (L.IndexOf(FLeaf.Items[FLeaf.Active]) >= 0) then
    Result := TDockItem(FLeaf.Items[FLeaf.Active])
  else
  begin
    Result := TDockItem(L[0]);
    // at the start the saved one may be shown later
    if (FManager = nil) or not FManager.FRestoring then
      FLeaf.Active := FLeaf.Items.IndexOf(Result);
  end;
end;

function TTHDockPane.ClientArea: TRect;
begin
  Result := Rect(0, CAP_H, Width, Height);
  if TabItems.Count > 1 then
    Dec(Result.Bottom, TAB_H);
  if Result.Bottom < Result.Top then
    Result.Bottom := Result.Top;
end;

procedure TTHDockPane.ArrangeForms;
var
  i: Integer;
  A: TDockItem;
  R: TRect;
  F: TForm;
begin
  if FLeaf = nil then
    Exit;
  A := ActiveItem;
  R := ClientArea;
  for i := 0 to FLeaf.Items.Count - 1 do
  begin
    F := TDockItem(FLeaf.Items[i]).Form;
    if (F = nil) or (F.Parent <> Self) then
      Continue;
    if TDockItem(FLeaf.Items[i]) = A then
    begin
      F.SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
      F.BringToFront;
    end
    else
      // a tab behind: out of sight, its size kept
      F.SetBounds(-30000, R.Top, R.Right - R.Left, R.Bottom - R.Top);
  end;
  Invalidate;
end;

procedure TTHDockPane.Resize;
begin
  inherited;
  // the lcl calls this on every autosize pass of the main form too (a text
  // set anywhere in it, e.g. the value editor on every move of the cursor):
  // only a real change arranges, it brings the forms to the front and repaints
  if (Width = FLastW) and (Height = FLastH) then
    Exit;
  FLastW := Width;
  FLastH := Height;
  ArrangeForms;
end;

function TTHDockPane.ButtonRect(Index: Integer): TRect;
begin
  // close at the right end, the pin left of it, the menu left of the pin
  case Index of
    BTN_MENU: Result := Rect(Width - 3 * BTN_W, 0, Width - 2 * BTN_W, CAP_H);
    BTN_PIN: Result := Rect(Width - 2 * BTN_W, 0, Width - BTN_W, CAP_H);
    // at the right end of the tabs
    BTN_GROUP: Result := Rect(Width - BTN_W, Height - TAB_H + 1, Width, Height);
  else
    Result := Rect(Width - BTN_W, 0, Width, CAP_H);
  end;
end;

function TTHDockPane.ButtonAt(X, Y: Integer): Integer;
var
  i: Integer;
begin
  Result := BTN_NONE;
  for i := BTN_MENU to BTN_CLOSE do
    if PtInRect(ButtonRect(i), Point(X, Y)) then
      Exit(i);
  if PtInRect(ButtonRect(BTN_GROUP), Point(X, Y)) and (TabItems.Count > 1) then
    Result := BTN_GROUP;
end;

function TTHDockPane.ButtonName(Index: Integer): string;
begin
  case Index of
    BTN_MENU: Result := SDockMenu;
    BTN_PIN:
      if FAuto then
        Result := SDockPin
      else
        Result := SDockAutoHide;
    BTN_GROUP:
      if FAuto then
        Result := SDockPinGroup
      else
        Result := SDockAutoHideGroup;
    BTN_CLOSE: Result := SDockClose;
  else
    Result := '';
  end;
end;

procedure TTHDockPane.CMHintShow(var Message: TCMHintShow);
var
  B: Integer;
begin
  B := ButtonAt(Message.HintInfo^.CursorPos.X, Message.HintInfo^.CursorPos.Y);
  Message.HintInfo^.HintStr := ButtonName(B);
  if B <> BTN_NONE then
    Message.HintInfo^.CursorRect := ButtonRect(B);
end;

procedure TTHDockPane.Paint;
var
  DC: HDC;
  R, TR: TRect;
  A: TDockItem;
  L: TList;
  i, x, w: Integer;
  Fnt, Sym, Old: HFONT;
  S: UnicodeString;
  G: WideChar;
  C: TColor;
  Sz: TSize;
begin
  DC := Canvas.Handle;
  A := ActiveItem;
  // caption
  R := Rect(0, 0, Width, CAP_H);
  FillColor(DC, R, THTheme.Footer);
  FillColor(DC, Rect(0, CAP_H - 1, Width, CAP_H), THTheme.Line);
  SetBkMode(DC, TRANSPARENT);
  Fnt := CreateUiFont(-12);
  Old := SelectObject(DC, Fnt);
  SetTextColor(DC, ColorToRGB(THTheme.Text));
  if Assigned(A) then
  begin
    S := UnicodeString(A.Form.Caption);
    TR := Rect(8, 0, Width - 3 * BTN_W - 4, CAP_H - 1);
    DrawTextW(DC, PWideChar(S), Length(S), TR, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
      DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
  // buttons
  Sym := CreateSymbolFont(-10);
  for i := BTN_MENU to BTN_CLOSE do
  begin
    TR := ButtonRect(i);
    Dec(TR.Bottom);
    C := THTheme.Text;
    if FHotButton = i then
      if i = BTN_CLOSE then
      begin
        // as at the tabs and the child windows
        FillColor(DC, TR, THTheme.CloseHot);
        C := THTheme.CloseHotText;
      end
      else
        FillColor(DC, TR, THTheme.SubHot);
    case i of
      BTN_MENU: G := GLYPH_CHEVRON_DOWN;
      BTN_PIN:
        if FAuto then
          G := GLYPH_PIN
        else
          G := GLYPH_PINNED;
    else
      G := GLYPH_CLOSE;
    end;
    DrawSymbolWith(DC, TR, G, ColorToRGB(C), Sym);
  end;
  // tabs
  L := TabItems;
  SetLength(FTabRects, 0);
  if L.Count > 1 then
  begin
    R := Rect(0, Height - TAB_H, Width, Height);
    FillColor(DC, R, THTheme.Footer);
    FillColor(DC, Rect(0, R.Top, Width, R.Top + 1), THTheme.Line);
    SetLength(FTabRects, L.Count);
    x := 0;
    for i := 0 to L.Count - 1 do
    begin
      S := UnicodeString(TDockItem(L[i]).Form.Caption);
      GetTextExtentPoint32W(DC, PWideChar(S), Length(S), Sz);
      w := Sz.cx + 20;
      TR := Rect(x, R.Top + 1, x + w, R.Bottom);
      FTabRects[i] := TR;
      if TDockItem(L[i]) = A then
      begin
        FillColor(DC, TR, THTheme.Window);
        FillColor(DC, Rect(TR.Left, TR.Bottom - 2, TR.Right, TR.Bottom), THTheme.AccFill);
        SetTextColor(DC, ColorToRGB(THTheme.Text));
      end
      else
        SetTextColor(DC, ColorToRGB(THTheme.TextSecondary));
      DrawTextW(DC, PWideChar(S), Length(S), TR, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
        DT_NOPREFIX);
      Inc(x, w);
    end;
    // over tabs that reach under it
    TR := ButtonRect(BTN_GROUP);
    if FHotButton = BTN_GROUP then
      FillColor(DC, TR, THTheme.SubHot)
    else
      FillColor(DC, TR, THTheme.Footer);
    if FAuto then
      G := GLYPH_PIN
    else
      G := GLYPH_PINNED;
    DrawSymbolWith(DC, TR, G, ColorToRGB(THTheme.Text), Sym);
  end;
  SelectObject(DC, Old);
  DeleteObject(Sym);
  DeleteObject(Fnt);
  // behind the window (seen only while it is laid out)
  R := ClientArea;
  FillColor(DC, R, THTheme.Window);
end;

procedure TTHDockPane.MenuClick(Sender: TObject);
var
  A: TDockItem;
begin
  A := ActiveItem;
  if A = nil then
    Exit;
  case TMenuItem(Sender).Tag of
    0: Application.QueueAsyncCall(FManager.AsyncFloat, PtrInt(A));
    1..4: PostMessage(A.Form.Handle, WM_SYSCOMMAND,
        SC_DOCKLEFT + (TMenuItem(Sender).Tag - 1) * $10, 0);
    5: Application.QueueAsyncCall(FManager.AsyncPin, PtrInt(A));
    6: Application.QueueAsyncCall(FManager.AsyncPinGroup, PtrInt(A));
    7: A.Form.Close;
  end;
end;

procedure TTHDockPane.PressButton(Index: Integer);
var
  i: Integer;
  M: TPopupMenu;
  MI: TMenuItem;
  P: TPoint;
begin
  case Index of
    BTN_CLOSE:
      if Assigned(ActiveItem) then
        ActiveItem.Form.Close;
    BTN_PIN:
      if Assigned(ActiveItem) then
        Application.QueueAsyncCall(FManager.AsyncPin, PtrInt(ActiveItem));
    BTN_GROUP:
      if Assigned(ActiveItem) then
        Application.QueueAsyncCall(FManager.AsyncPinGroup, PtrInt(ActiveItem));
    BTN_MENU:
      begin
        // owned by the main window: its menus are drawn in the theme
        M := TPopupMenu.Create(GetParentForm(Self));
        for i := 0 to 7 do
        begin
          if (i = 6) and (TabItems.Count < 2) then
            Continue;
          MI := TMenuItem.Create(M);
          case i of
            0: MI.Caption := SDockFloat;
            1: MI.Caption := SDockLeft;
            2: MI.Caption := SDockTop;
            3: MI.Caption := SDockRight;
            4: MI.Caption := SDockBottom;
            5: MI.Caption := ButtonName(BTN_PIN);
            6: MI.Caption := ButtonName(BTN_GROUP);
            7: MI.Caption := SDockClose;
          end;
          // the line before "Close"
          if i = 7 then
            M.Items.AddSeparator;
          MI.Tag := i;
          MI.OnClick := MenuClick;
          M.Items.Add(MI);
          if i = 0 then
            M.Items.AddSeparator;
        end;
        P := ClientToScreen(Point(ButtonRect(BTN_MENU).Left, CAP_H));
        M.Handle; // the theme sets the background of the menu handle
        ThemeMenus(GetParentForm(Self));
        M.PopUp(P.X, P.Y);
        Application.ReleaseComponent(M);
      end;
  end;
end;

procedure TTHDockPane.PressTab(Index: Integer);
var
  It: TDockItem;
begin
  It := TDockItem(TabItems[Index]);
  if FAuto then
  begin
    // each has its own pane, at the same place
    if FManager.FFly <> It then
      FManager.ShowFly(It.Form, True);
    Exit;
  end;
  FLeaf.Active := FLeaf.Items.IndexOf(It);
  ArrangeForms;
  if It.Form.CanFocus then
    It.Form.SetFocus;
end;

procedure TTHDockPane.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  FArmed := False;
  if Y < CAP_H then
  begin
    i := ButtonAt(X, Y);
    if i <> BTN_NONE then
      PressButton(i)
    else
    begin
      FArmed := True;
      FDownPos := Point(X, Y);
    end;
    Exit;
  end;
  if ButtonAt(X, Y) = BTN_GROUP then
  begin
    PressButton(BTN_GROUP);
    Exit;
  end;
  // a tab
  if (TabItems.Count > 1) and (Y >= Height - TAB_H) then
    for i := 0 to High(FTabRects) do
      if (i < TabItems.Count) and PtInRect(FTabRects[i], Point(X, Y)) then
      begin
        PressTab(i);
        Break;
      end;
end;

procedure TTHDockPane.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe, AccPress, AccCount);
end;

// the buttons of the caption, from two windows on the pin of the group and the
// tabs
function TTHDockPane.AccCount: Integer;
begin
  Result := BTN_CLOSE;
  if TabItems.Count > 1 then
    Result := BTN_GROUP + FTabItems.Count;
end;

procedure TTHDockPane.AccDescribe(Part: Integer; var Info: TTHAccInfo);
var
  A: TDockItem;
  It: TDockItem;
begin
  A := ActiveItem;
  if Part = 0 then
  begin
    Info.Role := ROLE_SYSTEM_PANE;
    if Assigned(A) then
      Info.Name := UnicodeString(A.Form.Caption);
    Exit;
  end;
  if Part <= BTN_GROUP then
  begin
    Info.Role := ROLE_SYSTEM_PUSHBUTTON;
    Info.Action := ACC_PRESS;
    Info.Bounds := ButtonRect(Part);
    Info.Name := UnicodeString(ButtonName(Part));
    if Part = BTN_MENU then
      Info.State := STATE_SYSTEM_HASPOPUP;
    Exit;
  end;
  It := TDockItem(TabItems[Part - BTN_GROUP - 1]);
  Info.Role := ROLE_SYSTEM_PAGETAB;
  Info.Name := UnicodeString(It.Form.Caption);
  Info.Action := ACC_SELECT;
  Info.State := STATE_SYSTEM_SELECTABLE;
  if It = A then
    Info.State := Info.State or STATE_SYSTEM_SELECTED;
  // as wide as painted last
  if Part - BTN_GROUP - 1 <= High(FTabRects) then
    Info.Bounds := FTabRects[Part - BTN_GROUP - 1];
end;

procedure TTHDockPane.AccPress(Part: Integer);
begin
  if Part > BTN_GROUP then
    PressTab(Part - BTN_GROUP - 1)
  else if Part > 0 then
    PressButton(Part);
end;

procedure TTHDockPane.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  B: Integer;
begin
  inherited;
  if FArmed and (ssLeft in Shift) and
    ((Abs(X - FDownPos.X) > 4) or (Abs(Y - FDownPos.Y) > 4)) then
  begin
    FArmed := False;
    if Assigned(ActiveItem) then
    begin
      MouseCapture := False;
      Application.QueueAsyncCall(FManager.AsyncDragOut, PtrInt(ActiveItem));
    end;
    Exit;
  end;
  B := ButtonAt(X, Y);
  if B <> FHotButton then
  begin
    FHotButton := B;
    Invalidate;
  end;
end;

procedure TTHDockPane.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  FArmed := False;
end;

procedure TTHDockPane.MouseLeave;
begin
  inherited;
  if FHotButton <> BTN_NONE then
  begin
    FHotButton := BTN_NONE;
    Invalidate;
  end;
end;

procedure TTHDockPane.DblClick;
var
  P: TPoint;
begin
  inherited;
  P := ScreenToClient(Mouse.CursorPos);
  if (P.Y < CAP_H) and (ButtonAt(P.X, P.Y) = BTN_NONE) and Assigned(ActiveItem) then
    Application.QueueAsyncCall(FManager.AsyncFloat, PtrInt(ActiveItem));
end;

{ ---------- TTHDockStrip ---------- }

constructor TTHDockStrip.Create(AOwner: TComponent; AManager: TTHDockManager; ASide: TDockSide);
begin
  inherited Create(AOwner);
  FManager := AManager;
  FSide := ASide;
  ControlStyle := ControlStyle + [csOpaque];
  Color := THTheme.Window;
  Align := DOCK_ALIGN[ASide];
  if SideIsWidth(ASide) then
    Width := STRIP_W
  else
    Height := STRIP_W;
end;

function TTHDockStrip.Items: TList;
var
  i: Integer;
  It: TDockItem;
begin
  Result := TList.Create;
  for i := 0 to FManager.FItems.Count - 1 do
  begin
    It := TDockItem(FManager.FItems[i]);
    if Assigned(It.AutoPane) and (It.AutoSide = FSide) and ItemShown(It) then
      Result.Add(It);
  end;
end;

function TTHDockStrip.TabAt(X, Y: Integer): TDockItem;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to High(FTabs) do
    if PtInRect(FTabs[i].R, Point(X, Y)) then
      Exit(FTabs[i].Item);
end;

// rotated by 90 degrees on the left and right, read from top to bottom
function StripFont(Side: TDockSide): HFONT;
begin
  if SideIsWidth(Side) then
    Result := CreateUiFont(-12, FW_NORMAL, 2700)
  else
    Result := CreateUiFont(-12);
end;

procedure TTHDockStrip.Arrange;
const
  MARGIN = 4;
  SPACE = 2;               // between the tabs of a block
var
  L: TList;
  // the blocks: Items from First[i] on in FTabs, sorted by Want
  First, Want, Len, Pos: TIntArray;
  Lens: TIntArray;         // of the tabs
  DC: HDC;
  Fnt, Old: HFONT;
  Origin: Integer;

  function StartOf(const R: TRect): Integer;
  begin
    if SideIsWidth(FSide) then
      Result := R.Top - Origin
    else
      Result := R.Left - Origin;
  end;

  function EndOf(const R: TRect): Integer;
  begin
    if SideIsWidth(FSide) then
      Result := R.Bottom - Origin
    else
      Result := R.Right - Origin;
  end;

  procedure AddTab(It: TDockItem);
  var
    n: Integer;
    S: UnicodeString;
    Sz: TSize;
  begin
    L.Remove(It);
    n := Length(FTabs);
    SetLength(FTabs, n + 1);
    SetLength(Lens, n + 1);
    FTabs[n].Item := It;
    S := UnicodeString(It.Form.Caption);
    GetTextExtentPoint32W(DC, PWideChar(S), Length(S), Sz);
    Lens[n] := Sz.cx + 20;
  end;

  // the tabs from AFirst on: beside the pane that slides out, and where the place
  // is among the other hidden ones
  procedure AddBlock(AFirst: Integer);
  var
    n, i: Integer;
    A, Fly, All: TRect;
    It: TDockItem;
  begin
    if AFirst = Length(FTabs) then
      Exit;
    n := Length(First);
    SetLength(First, n + 1);
    SetLength(Want, n + 1);
    SetLength(Len, n + 1);
    First[n] := AFirst;
    Len[n] := -SPACE;
    for i := AFirst to High(FTabs) do
      Inc(Len[n], Lens[i] + SPACE);
    It := FTabs[AFirst].Item;
    A := FManager.FlyRect(nil);
    Fly := FManager.HomeRect(It, A);
    All := FManager.HomeRect(It, A, True);
    Want[n] := MARGIN + Max(StartOf(Fly), Min(StartOf(All), EndOf(Fly) - Len[n] - 2 * MARGIN));
  end;

  // in the order of the tree
  procedure AddPlaces(N: TTHDockNode);
  var
    i, n0: Integer;
  begin
    if N = nil then
      Exit;
    if not N.IsLeaf then
    begin
      for i := 0 to N.Children.Count - 1 do
        AddPlaces(TTHDockNode(N.Children[i]));
      Exit;
    end;
    n0 := Length(FTabs);
    for i := 0 to N.Items.Count - 1 do
      if (TDockItem(N.Items[i]).Home = N) and (L.IndexOf(N.Items[i]) >= 0) then
        AddTab(TDockItem(N.Items[i]));
    AddBlock(n0);
  end;

  // stable
  function SortedBlocks: TIntArray;
  var
    i, j, k: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(First));
    for i := 0 to High(First) do
    begin
      j := i;
      while (j > 0) and (Want[Result[j - 1]] > Want[i]) do
      begin
        k := Result[j - 1];
        Result[j] := k;
        Dec(j);
      end;
      Result[j] := i;
    end;
  end;

var
  Order, W2, L2: TIntArray;
  i, j, n, Last, P: Integer;
  It: TDockItem;
begin
  FTabs := nil;
  First := nil;
  Want := nil;
  Len := nil;
  Lens := nil;
  if SideIsWidth(FSide) then
    Origin := Top
  else
    Origin := Left;
  DC := GetDC(0);
  Fnt := StripFont(FSide);
  Old := SelectObject(DC, Fnt);
  L := Items;
  try
    AddPlaces(FManager.FZones[FSide].Root);
    // without a place (of an older layout): by their groups
    while L.Count > 0 do
    begin
      It := TDockItem(L[0]);
      n := Length(FTabs);
      AddTab(It);
      i := 0;
      while i < L.Count do
        if TDockItem(L[i]).AutoGroup = It.AutoGroup then
          AddTab(TDockItem(L[i]))
        else
          Inc(i);
      AddBlock(n);
    end;
  finally
    L.Free;
    SelectObject(DC, Old);
    DeleteObject(Fnt);
    ReleaseDC(0, DC);
  end;
  Order := SortedBlocks;
  W2 := nil;
  L2 := nil;
  SetLength(W2, Length(Order));
  SetLength(L2, Length(Order));
  for i := 0 to High(Order) do
  begin
    W2[i] := Want[Order[i]];
    L2[i] := Len[Order[i]];
  end;
  if SideIsWidth(FSide) then
    Last := Height - MARGIN
  else
    Last := Width - MARGIN;
  Pos := PlaceBlocks(W2, L2, MARGIN, Last, 8);
  for i := 0 to High(Order) do
  begin
    n := Order[i];
    if n = High(First) then
      Last := High(FTabs)
    else
      Last := First[n + 1] - 1;
    P := Pos[i];
    for j := First[n] to Last do
    begin
      if SideIsWidth(FSide) then
        FTabs[j].R := Rect(0, P, Width, P + Lens[j])
      else
        FTabs[j].R := Rect(P, 0, P + Lens[j], Height);
      Inc(P, Lens[j] + SPACE);
    end;
  end;
end;

function TTHDockStrip.TabRect(It: TDockItem): TRect;
var
  i: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  Arrange;
  for i := 0 to High(FTabs) do
    if FTabs[i].Item = It then
      Exit(FTabs[i].R);
end;

procedure TTHDockStrip.Paint;
var
  DC: HDC;
  i: Integer;
  It: TDockItem;
  Fnt, Old: HFONT;
  S: UnicodeString;
  Sz: TSize;
  R, Bar: TRect;
  Hot: Boolean;
begin
  FManager.QueueArm;
  Arrange;
  DC := Canvas.Handle;
  FillColor(DC, ClientRect, THTheme.Window);
  Fnt := StripFont(FSide);
  Old := SelectObject(DC, Fnt);
  SetBkMode(DC, TRANSPARENT);
  for i := 0 to High(FTabs) do
  begin
    It := FTabs[i].Item;
    R := FTabs[i].R;
    S := UnicodeString(It.Form.Caption);
    GetTextExtentPoint32W(DC, PWideChar(S), Length(S), Sz);
    Hot := (It = FHot) or (It = FManager.FFly);
    if It = FHot then
      FillColor(DC, R, THTheme.SubHot);
    // the bar at the inner side
    Bar := InnerEdge(FSide, R, 3);
    if Hot then
      FillColor(DC, Bar, THTheme.AccFill)
    else
      FillColor(DC, Bar, THTheme.Line);
    if Hot then
      SetTextColor(DC, ColorToRGB(THTheme.Text))
    else
      SetTextColor(DC, ColorToRGB(THTheme.TextSecondary));
    if SideIsWidth(FSide) then
      // the top of the letters points to the right: start at the right
      TextOutW(DC, (Width + Sz.cy) div 2, R.Top + 10, PWideChar(S), Length(S))
    else
      TextOutW(DC, R.Left + 10, (Height - Sz.cy) div 2, PWideChar(S), Length(S));
  end;
  SelectObject(DC, Old);
  DeleteObject(Fnt);
end;

// the tabs lie beside their places
procedure TTHDockStrip.Resize;
begin
  inherited;
  Invalidate;
end;

procedure TTHDockStrip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  It: TDockItem;
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  It := TabAt(X, Y);
  if It <> nil then
    PressTab(It);
end;

procedure TTHDockStrip.PressTab(It: TDockItem);
begin
  if FManager.FFly = It then
    FManager.HideFly
  else
    FManager.ShowFly(It.Form, True);
end;

procedure TTHDockStrip.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe, AccPress, AccCount);
end;

// the tabs as painted last
function TTHDockStrip.AccCount: Integer;
begin
  Result := Length(FTabs);
end;

procedure TTHDockStrip.AccDescribe(Part: Integer; var Info: TTHAccInfo);
var
  L: TList;
begin
  if Part = 0 then
  begin
    Info.Role := ROLE_SYSTEM_PAGETABLIST;
    Exit;
  end;
  Info.Role := ROLE_SYSTEM_PAGETAB;
  // a window closed since then is not in the list any more
  L := Items;
  try
    if L.IndexOf(FTabs[Part - 1].Item) < 0 then
    begin
      Info.State := STATE_SYSTEM_INVISIBLE;
      Exit;
    end;
  finally
    L.Free;
  end;
  Info.Name := UnicodeString(FTabs[Part - 1].Item.Form.Caption);
  Info.Action := ACC_OPEN;
  Info.Bounds := FTabs[Part - 1].R;
  Info.State := STATE_SYSTEM_SELECTABLE;
  if FTabs[Part - 1].Item = FManager.FFly then
    Info.State := Info.State or STATE_SYSTEM_SELECTED;
end;

procedure TTHDockStrip.AccPress(Part: Integer);
begin
  if Part > 0 then
    PressTab(FTabs[Part - 1].Item);
end;

procedure TTHDockStrip.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  It: TDockItem;
begin
  inherited;
  It := TabAt(X, Y);
  if It <> FHot then
  begin
    FHot := It;
    FHotSince := GetTickCount64;
    Invalidate;
  end;
end;

procedure TTHDockStrip.MouseLeave;
begin
  inherited;
  if FHot <> nil then
  begin
    FHot := nil;
    Invalidate;
  end;
end;

{ ---------- TTHDockFlyGrip ---------- }

constructor TTHDockFlyGrip.Create(AOwner: TComponent; AManager: TTHDockManager);
begin
  inherited Create(AOwner);
  FManager := AManager;
  ControlStyle := ControlStyle + [csOpaque];
end;

procedure TTHDockFlyGrip.Paint;
var
  DC: HDC;
begin
  DC := Canvas.Handle;
  FillColor(DC, ClientRect, THTheme.Window);
  if Width > Height then
    FillColor(DC, Rect(0, Height div 2, Width, Height div 2 + 1), THTheme.Line)
  else
    FillColor(DC, Rect(Width div 2, 0, Width div 2 + 1, Height), THTheme.Line);
end;

procedure TTHDockFlyGrip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  FDown := Button = mbLeft;
end;

procedure TTHDockFlyGrip.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  It: TDockItem;
  P: TPoint;
  A: TRect;
  L: TList;
  i: Integer;
begin
  inherited;
  It := FManager.FFly;
  if not FDown or not (ssLeft in Shift) or (It = nil) or (Parent = nil) then
    Exit;
  P := Parent.ScreenToClient(Mouse.CursorPos);
  // anchored at the edge of its side: that edge stays
  A := FManager.FlyRect(It);
  It.AutoSize := DistFromOuter(It.AutoSide, A, P) + GRIP div 2;
  if It.AutoSize < MIN_FLY then
    It.AutoSize := MIN_FLY;
  // the windows of the group keep one size
  L := TList.Create;
  try
    FManager.GroupOf(It, L);
    for i := 0 to L.Count - 1 do
    begin
      TDockItem(L[i]).AutoSize := It.AutoSize;
      TDockItem(L[i]).AutoSized := True;
    end;
  finally
    L.Free;
  end;
  FManager.PlaceFly;
end;

procedure TTHDockFlyGrip.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  FDown := False;
  // the focus back into the window
  if Assigned(FManager.FFly) then
    Application.QueueAsyncCall(FManager.AsyncFlyFocus, PtrInt(FManager.FFly));
end;

{ ---------- TTHDockZone ---------- }

constructor TTHDockZone.Create(AOwner: TComponent; ASide: TDockSide);
begin
  inherited Create(AOwner);
  FSide := ASide;
  FDrag := -2;
  ControlStyle := ControlStyle + [csOpaque];
  Color := THTheme.Window;
  if SideIsWidth(ASide) then
    FSize := 280
  else
    FSize := 200;
  Align := DOCK_ALIGN[ASide];
  if SideIsWidth(ASide) then
    Width := FSize
  else
    Height := FSize;
end;

destructor TTHDockZone.Destroy;
begin
  inherited;
end;

procedure TTHDockZone.SetSize(Value: Integer);
var
  Max: Integer;
begin
  if Value < 2 * MIN_PANE then
    Value := 2 * MIN_PANE;
  if Assigned(Owner) and (Owner is TControl) then
  begin
    Max := SideLen(FSide, Rect(0, 0, TControl(Owner).ClientWidth, TControl(Owner).ClientHeight)) - 160;
    if (Max > 2 * MIN_PANE) and (Value > Max) then
      Value := Max;
  end;
  FSize := Value;
  FManager.FitZones;
end;

function TTHDockZone.GetExtent: Integer;
begin
  Result := SideLen(FSide, Rect(0, 0, Width, Height));
end;

{ the lcl orders the bars at the right and at the bottom by their outer edge: a
  zone growing over it would change places with the strip or the status bar }
procedure TTHDockZone.SetExtent(Value: Integer);
var
  D: Integer;
begin
  D := Extent - Value;
  if D = 0 then
    Exit;
  case FSide of
    dsLeft: Width := Value;
    dsTop: Height := Value;
    dsRight: SetBounds(Left + D, Top, Value, Height);
    dsBottom: SetBounds(Left, Top + D, Width, Value);
  end;
end;

function TTHDockZone.GripRect: TRect;
begin
  // at the edge towards the workspace
  Result := InnerEdge(FSide, Rect(0, 0, Width, Height), GRIP);
end;

procedure TTHDockZone.SplitParts(N, Also: TTHDockNode; Hidden: Boolean; const R: TRect; Parts: TList;
  out Rects: TRectArray; out Shares: TDoubleArray);
var
  i, Avail, Pos, Len, Last: Integer;
  Total: Double;
begin
  Rects := nil;
  Shares := nil;
  Parts.Clear;
  for i := 0 to N.Children.Count - 1 do
    if (N.Children[i] = Also) or TTHDockNode(N.Children[i]).IsOpen or
      (Hidden and HidesOpen(TTHDockNode(N.Children[i]))) then
      Parts.Add(N.Children[i]);
  if Parts.Count = 0 then
    Exit;
  SetLength(Rects, Parts.Count);
  SetLength(Shares, Parts.Count);
  if N.Horizontal then
    Avail := R.Right - R.Left - (Parts.Count - 1) * GAP
  else
    Avail := R.Bottom - R.Top - (Parts.Count - 1) * GAP;
  Total := 0;
  for i := 0 to Parts.Count - 1 do
  begin
    Shares[i] := TTHDockNode(Parts[i]).Weight;
    Total := Total + Shares[i];
  end;
  if Total <= 0 then
    Total := 1;
  // every open part at least MIN_PANE, when there is room (a part that was
  // closed while its neighbours were changed may have kept no share)
  if Avail >= Parts.Count * MIN_PANE then
  begin
    for i := 0 to Parts.Count - 1 do
      if Avail * Shares[i] / Total < MIN_PANE then
        Shares[i] := MIN_PANE * Total / Avail;
    Total := 0;
    for i := 0 to Parts.Count - 1 do
      Total := Total + Shares[i];
  end;
  if N.Horizontal then
    Pos := R.Left
  else
    Pos := R.Top;
  if N.Horizontal then
    Last := R.Right
  else
    Last := R.Bottom;
  for i := 0 to Parts.Count - 1 do
  begin
    if i = Parts.Count - 1 then
      Len := Last - Pos
    else
      Len := Round(Avail * Shares[i] / Total);
    if N.Horizontal then
      Rects[i] := Rect(Pos, R.Top, Pos + Len, R.Bottom)
    else
      Rects[i] := Rect(R.Left, Pos, R.Right, Pos + Len);
    Inc(Pos, Len + GAP);
  end;
end;

function TTHDockZone.RectOf(Leaf: TTHDockNode; const R: TRect; Hidden: Boolean): TRect;
var
  P: TTHDockNode;
  Parts: TList;
  Rects: TRectArray;
  Shares: TDoubleArray;
begin
  P := Leaf.Parent;
  if P = nil then
    Exit(R);
  Result := RectOf(P, R, Hidden);
  Parts := TList.Create;
  try
    SplitParts(P, Leaf, Hidden, Result, Parts, Rects, Shares);
    Result := Rects[Parts.IndexOf(Leaf)];
  finally
    Parts.Free;
  end;
end;

function TTHDockZone.CoverRect(Leaf: TTHDockNode; const R: TRect): TRect;
var
  N, P: TTHDockNode;
  Own, C: TRect;
  i, Best, Along: Integer;

  // the open leaf of N at the side of the hidden one
  function LeafBeside(ANode: TTHDockNode; Before: Boolean): TTHDockNode;
  var
    j: Integer;
    Child: TTHDockNode;
  begin
    if ANode.IsLeaf then
      Exit(ANode);
    Child := nil;
    for j := 0 to ANode.Children.Count - 1 do
      if TTHDockNode(ANode.Children[j]).IsOpen then
      begin
        Child := TTHDockNode(ANode.Children[j]);
        // the first one; of parts in the same direction before it the last one
        if not (Before and (ANode.Horizontal = P.Horizontal)) then
          Break;
      end;
    Result := LeafBeside(Child, Before);
  end;

  procedure Take(ANode: TTHDockNode; Before: Boolean);
  begin
    C := RectOf(LeafBeside(ANode, Before), R);
    if SideIsWidth(FSide) then
      Along := Min(C.Bottom, Own.Bottom) - Max(C.Top, Own.Top)
    else
      Along := Min(C.Right, Own.Right) - Max(C.Left, Own.Left);
    if Along > Best then
    begin
      Best := Along;
      CoverRect := C;
    end;
  end;

begin
  Own := RectOf(Leaf, R);
  Result := Own;
  if Leaf.IsOpen then
    Exit;
  N := Leaf;
  while (N.Parent <> nil) and not N.Parent.IsOpen do
    N := N.Parent;
  P := N.Parent;
  if P = nil then
    Exit(R);
  // the open one before and the one after, whichever has more of its place
  Best := Low(Integer);
  for i := P.Children.IndexOf(N) - 1 downto 0 do
    if TTHDockNode(P.Children[i]).IsOpen then
    begin
      Take(TTHDockNode(P.Children[i]), True);
      Break;
    end;
  for i := P.Children.IndexOf(N) + 1 to P.Children.Count - 1 do
    if TTHDockNode(P.Children[i]).IsOpen then
    begin
      Take(TTHDockNode(P.Children[i]), False);
      Break;
    end;
end;

procedure TTHDockZone.LayoutNode(N: TTHDockNode; const R: TRect);
var
  i, n0: Integer;
  C: TTHDockNode;
  Open: TList;
  Rects: TRectArray;
  Shares: TDoubleArray;
begin
  N.Bounds := R;
  if N.IsLeaf then
  begin
    if N.Pane <> nil then
    begin
      N.Pane.Visible := N.IsOpen;
      if N.Pane.Visible then
      begin
        N.Pane.SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
        N.Pane.ArrangeForms;
      end;
    end;
    Exit;
  end;
  for i := 0 to N.Children.Count - 1 do
    if not TTHDockNode(N.Children[i]).IsOpen then
      LayoutNode(TTHDockNode(N.Children[i]), Rect(0, 0, 0, 0));
  Open := TList.Create;
  try
    SplitParts(N, nil, False, R, Open, Rects, Shares);
    for i := 0 to Open.Count - 1 do
    begin
      C := TTHDockNode(Open[i]);
      C.Weight := Shares[i];
      LayoutNode(C, Rects[i]);
      if i < Open.Count - 1 then
      begin
        n0 := Length(FGaps);
        SetLength(FGaps, n0 + 1);
        FGaps[n0].Split := N;
        FGaps[n0].Index := N.Children.IndexOf(C);
        FGaps[n0].Next := N.Children.IndexOf(Open[i + 1]);
        if N.Horizontal then
          FGaps[n0].R := Rect(Rects[i].Right, R.Top, Rects[i].Right + GAP, R.Bottom)
        else
          FGaps[n0].R := Rect(R.Left, Rects[i].Bottom, R.Right, Rects[i].Bottom + GAP);
      end;
    end;
  finally
    Open.Free;
  end;
end;

procedure TTHDockZone.Layout;
var
  R: TRect;
begin
  SetLength(FGaps, 0);
  if FRoot = nil then
    Exit;
  R := WithoutInnerEdge(FSide, ClientRect, GRIP);
  LayoutNode(FRoot, R);
  Invalidate;
  // the tabs beside the places
  if FManager.FStrips[FSide].Visible then
    FManager.FStrips[FSide].Invalidate;
end;

procedure TTHDockZone.Resize;
begin
  inherited;
  // as with the pane: only a real change lays out anew
  if (Width = FLastW) and (Height = FLastH) then
    Exit;
  FLastW := Width;
  FLastH := Height;
  Layout;
end;

procedure TTHDockZone.Paint;
var
  i: Integer;
begin
  Canvas.Brush.Color := THTheme.Window;
  Canvas.FillRect(ClientRect);
  // a thin line between the zone and the workspace
  Canvas.Brush.Color := THTheme.Line;
  Canvas.FillRect(InnerEdge(FSide, Rect(0, 0, Width, Height), 1));
  for i := 0 to High(FGaps) do
  begin
    Canvas.Brush.Color := THTheme.Window;
    Canvas.FillRect(FGaps[i].R);
  end;
end;

function TTHDockZone.GapAt(X, Y: Integer): Integer;
var
  i: Integer;
begin
  Result := -2;
  if PtInRect(GripRect, Point(X, Y)) then
    Exit(-1);
  for i := 0 to High(FGaps) do
    if PtInRect(FGaps[i].R, Point(X, Y)) then
      Exit(i);
end;

procedure TTHDockZone.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  FDrag := GapAt(X, Y);
  if FDrag = -2 then
    Exit;
  if FDrag = -1 then
  begin
    if SideIsWidth(FSide) then
      FDragPos := ClientToScreen(Point(X, Y)).X
    else
      FDragPos := ClientToScreen(Point(X, Y)).Y;
  end
  else if FGaps[FDrag].Split.Horizontal then
    FDragPos := X
  else
    FDragPos := Y;
  MouseCapture := True;
end;

procedure TTHDockZone.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  G, Horz: Boolean;
  i, n, D, LenA, LenB: Integer;
  A, B: TTHDockNode;
  K: Double;
  Total: Double;
  P: TPoint;
begin
  inherited;
  if FDrag = -2 then
  begin
    i := GapAt(X, Y);
    if i = -1 then
      G := SideIsWidth(FSide)
    else if i >= 0 then
      G := FGaps[i].Split.Horizontal
    else
    begin
      Cursor := crDefault;
      Exit;
    end;
    if G then
      Cursor := crSizeWE
    else
      Cursor := crSizeNS;
    Exit;
  end;
  if FDrag = -1 then
  begin
    // the size of the zone; the zone moves with it: screen coordinates
    P := ClientToScreen(Point(X, Y));
    if SideIsWidth(FSide) then
      D := P.X - FDragPos
    else
      D := P.Y - FDragPos;
    if D = 0 then
      Exit;
    // only the workspace gives way, not the zone at the other side; at the
    // smallest or largest size the mouse has to come back to the grip
    i := Extent;
    n := FManager.FreeRoom(FSide);
    if SideIsFirst(FSide) then
      D := Min(D, n)
    else
      D := Max(D, -n);
    if D = 0 then
      Exit;
    if SideIsFirst(FSide) then
    begin
      Size := i + D;
      Inc(FDragPos, Extent - i);
    end
    else
    begin
      Size := i - D;
      Dec(FDragPos, Extent - i);
    end;
    FManager.UpdateMdi;
    Exit;
  end;
  // a gap between two windows
  Horz := FGaps[FDrag].Split.Horizontal;
  if Horz then
    D := X - FDragPos
  else
    D := Y - FDragPos;
  if D = 0 then
    Exit;
  A := TTHDockNode(FGaps[FDrag].Split.Children[FGaps[FDrag].Index]);
  B := TTHDockNode(FGaps[FDrag].Split.Children[FGaps[FDrag].Next]);
  if Horz then
  begin
    LenA := A.Bounds.Right - A.Bounds.Left;
    LenB := B.Bounds.Right - B.Bounds.Left;
  end
  else
  begin
    LenA := A.Bounds.Bottom - A.Bounds.Top;
    LenB := B.Bounds.Bottom - B.Bounds.Top;
  end;
  if LenA + D < MIN_PANE then
    D := MIN_PANE - LenA;
  if LenB - D < MIN_PANE then
    D := LenB - MIN_PANE;
  if (D = 0) or (LenA + LenB <= 0) then
    Exit;
  Total := A.Weight + B.Weight;
  K := Total / (LenA + LenB);
  A.Weight := (LenA + D) * K;
  B.Weight := Total - A.Weight;
  Inc(FDragPos, D);
  Layout;
  Update;
end;

procedure TTHDockZone.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FDrag <> -2 then
  begin
    FDrag := -2;
    MouseCapture := False;
  end;
end;

{ ---------- TTHDockManager ---------- }

procedure DockThemeListener(Dark, WasDark: Boolean);
begin
  if Assigned(GManager) then
    GManager.ThemeChanged;
end;

constructor TTHDockManager.Create;
begin
  inherited;
  FItems := TList.Create;
  FNotifier := TTHDockNotifier.Create(nil);
  FNotifier.FManager := Self;
  AddThemeListener(DockThemeListener);
end;

procedure TTHDockNotifier.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent is TForm) and Assigned(FManager) then
    FManager.FormFreed(TForm(AComponent));
end;

{ a tool window is freed: out of the tree, without touching it any more }
procedure TTHDockManager.FormFreed(F: TForm);
var
  i: Integer;
  It: TDockItem;
begin
  for i := 0 to FItems.Count - 1 do
  begin
    It := TDockItem(FItems[i]);
    if It.Form = F then
    begin
      It.Form := nil;
      if Assigned(It.AutoPane) then
        ClearAuto(It);
      if Assigned(It.Leaf) then
      begin
        Inc(FUpdating);
        try
          Detach(It);
        finally
          Dec(FUpdating);
        end;
      end;
      if FDragForm = F then
        FDragForm := nil;
    end;
  end;
end;

destructor TTHDockManager.Destroy;
var
  i: Integer;
begin
  Application.RemoveAsyncCalls(Self);
  RemoveThemeListener(DockThemeListener);
  HideGuides;
  FNotifier.FManager := nil;
  FNotifier.Free;
  for i := 0 to FItems.Count - 1 do
    TDockItem(FItems[i]).Free;
  FItems.Free;
  inherited;
end;

procedure TTHDockManager.Install(AHost: TForm; ATopBelow, ABottomAbove: TControl);
var
  S: TDockSide;
begin
  FHost := AHost;
  FTopBelow := ATopBelow;
  FBottomAbove := ABottomAbove;
  // the strips before the zones: they lie at the outer edge
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FStrips[S] := TTHDockStrip.Create(AHost, Self, S);
    FStrips[S].Visible := False;
    FStrips[S].Parent := AHost;
  end;
  FGrip := TTHDockFlyGrip.Create(AHost, Self);
  FGrip.Visible := False;
  FGrip.Parent := AHost;
  FTimer := TTimer.Create(AHost);
  FTimer.Enabled := False;
  FTimer.Interval := 100;
  FTimer.OnTimer := FlyTimer;
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FZones[S] := TTHDockZone.Create(AHost, S);
    FZones[S].FManager := Self;
    FZones[S].Visible := False;
    FZones[S].Parent := AHost;
  end;
end;

function TTHDockManager.FindKey(const Key: string): TDockItem;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FItems.Count - 1 do
    if TDockItem(FItems[i]).Key = Key then
      Exit(TDockItem(FItems[i]));
end;

function TTHDockManager.NewItem(const Key: string): TDockItem;
begin
  Result := TDockItem.Create;
  Result.Key := Key;
  FItems.Add(Result);
end;

procedure TTHDockManager.GroupOf(Item: TDockItem; L: TList);

  procedure Take(It: TDockItem);
  begin
    if Assigned(It.AutoPane) and (It.AutoSide = Item.AutoSide) and
      (It.AutoGroup = Item.AutoGroup) and (L.IndexOf(It) < 0) then
      L.Add(It);
  end;

var
  i: Integer;
begin
  L.Clear;
  if Assigned(Item.Home) then
    for i := 0 to Item.Home.Items.Count - 1 do
      Take(TDockItem(Item.Home.Items[i]));
  for i := 0 to FItems.Count - 1 do
    Take(TDockItem(FItems[i]));
end;

procedure TTHDockManager.RegisterForm(const Key: string; GetForm: TDockGetForm);
begin
  // the first registration of a key stays (the tool windows register before
  // the modules)
  if FindKey(Key) = nil then
    NewItem(Key).GetForm := GetForm;
end;

procedure TTHDockManager.UnregisterForm(const Key: string);
var
  It: TDockItem;
begin
  It := FindKey(Key);
  if (It = nil) or (Key = '') then
    Exit;
  if It.Form <> nil then
    FormFreed(It.Form);
  // the item stays, a pane may still have it in its tabs until it is painted
  It.Key := '';
  It.GetForm := nil;
end;

function TTHDockManager.ItemOf(F: TForm): TDockItem;
var
  i: Integer;
begin
  Result := nil;
  if F = nil then
    Exit;
  for i := 0 to FItems.Count - 1 do
    if TDockItem(FItems[i]).Form = F then
      Exit(TDockItem(FItems[i]));
  // the first time: the window of its kind, not a second one (the calculator
  // also opens as a modal dialog)
  if fsModal in F.FormState then
    Exit;
  Result := FindKey(F.ClassName);
  // one of several of a class
  if (Result = nil) and (F.Name <> '') then
    Result := FindKey(F.Name);
  if Assigned(Result) and (Result.Form = nil) then
  begin
    Result.Form := F;
    F.FreeNotification(FNotifier);
  end
  else
    Result := nil;
end;

function TTHDockManager.IsDocked(F: TForm): Boolean;
var
  I: TDockItem;
begin
  Result := False;
  if (F = nil) or (F.Parent = nil) then
    Exit;
  I := ItemOf(F);
  Result := Assigned(I) and (Assigned(I.Leaf) or Assigned(I.AutoPane));
end;

function TTHDockManager.PlaceOf(F: TForm; out Side: TDockSide): TDockPlace;
var
  I: TDockItem;
  Z: TTHDockZone;
begin
  Side := Low(TDockSide);
  I := ItemOf(F);
  if I = nil then
    Exit(dpFloating);
  if Assigned(I.AutoPane) then
  begin
    Side := I.AutoSide;
    Exit(dpAutoHide);
  end;
  // an empty zone has no root: ZoneOf(nil) would find it
  if I.Leaf = nil then
    Exit(dpFloating);
  Z := ZoneOf(I.Leaf);
  if Z = nil then
    Exit(dpFloating);
  Side := Z.Side;
  Result := dpDocked;
end;

function TTHDockManager.IsShown(F: TForm): Boolean;
var
  I: TDockItem;
begin
  if (F = nil) or not F.Visible then
    Exit(False);
  I := ItemOf(F);
  if I = nil then
    Exit(True);
  if Assigned(I.AutoPane) then
    Exit(FFly = I);
  Result := (I.Leaf = nil) or (I.Leaf.Pane = nil) or (I.Leaf.Pane.ActiveItem = I);
end;

function TTHDockManager.IsAutoHidden(F: TForm): Boolean;
var
  I: TDockItem;
begin
  I := ItemOf(F);
  Result := Assigned(I) and Assigned(I.AutoPane);
end;

function TTHDockManager.FlyForm: TForm;
begin
  Result := nil;
  if Assigned(FFly) then
    Result := FFly.Form;
end;

procedure TTHDockManager.MakeAuto(Item: TDockItem; Side: TDockSide; Size, Group: Integer);
var
  Leaf: TTHDockNode;
  P: TTHDockPane;
begin
  Leaf := TTHDockNode.Create(True);
  Leaf.Items.Add(Item);
  Leaf.Active := 0;
  P := TTHDockPane.Create(FHost);
  P.FManager := Self;
  P.FLeaf := Leaf;
  P.FAuto := True;
  P.Visible := False;
  P.Parent := FHost;
  // before the form moves in: so it stays shown for the lcl
  ArmAuto(P);
  Leaf.Pane := P;
  Item.AutoSide := Side;
  Item.AutoSize := Size;
  Item.AutoGroup := Group;
  Item.AutoSized := False;
  // into the pane like into a docked one; it belongs to no zone
  Attach(Item, Leaf);
  Item.Leaf := nil;
  Item.AutoLeaf := Leaf;
  Item.AutoPane := P;
end;

{ an auto hidden pane counts as visible for the lcl, windows alone hides it
  (see ShowFly): otherwise the form in it would get OnHide when it is pinned
  away and OnShow on the first slide. possible only with the host on the
  screen; at the start the strips ask for it as soon as they paint }
procedure TTHDockManager.ArmAuto(P: TTHDockPane);
begin
  if (P = nil) or P.Visible or (FHost = nil) or not FHost.HandleAllocated or
    not IsWindowVisible(FHost.Handle) then
    Exit;
  P.Visible := True;
  if P.HandleAllocated and ((FFly = nil) or (FFly.AutoPane <> P)) then
    ShowWindow(P.Handle, SW_HIDE);
end;

procedure TTHDockManager.QueueArm;
var
  i: Integer;
  It: TDockItem;
begin
  if FArmQueued then
    Exit;
  for i := 0 to FItems.Count - 1 do
  begin
    It := TDockItem(FItems[i]);
    if Assigned(It.AutoPane) and not It.AutoPane.Visible then
    begin
      FArmQueued := True;
      Application.QueueAsyncCall(AsyncArm, 0);
      Exit;
    end;
  end;
end;

procedure TTHDockManager.AsyncArm(Data: PtrInt);
var
  i: Integer;
begin
  FArmQueued := False;
  for i := 0 to FItems.Count - 1 do
    ArmAuto(TDockItem(FItems[i]).AutoPane);
end;

procedure TTHDockManager.ClearAuto(Item: TDockItem);
var
  P: TTHDockPane;
begin
  if Item.AutoPane = nil then
    Exit;
  if FFly = Item then
  begin
    FFly := nil;
    FGrip.Visible := False;
  end;
  P := Item.AutoPane;
  Item.AutoPane := nil;
  P.FLeaf := nil;
  P.Visible := False;
  Application.ReleaseComponent(P);
  Item.AutoLeaf.Free;
  Item.AutoLeaf := nil;
  DropHome(Item);
  UpdateStrips;
end;

procedure TTHDockManager.HideItem(Item: TDockItem; All: Boolean);
var
  It: TDockItem;
  Leaf: TTHDockNode;
  Z: TTHDockZone;
  L: TList;
  i, Size, G: Integer;

  // the next tab comes to the front, the last one: the one before
  procedure NextTab;
  var
    j, Old: Integer;
  begin
    Old := Leaf.Active;
    for j := Old + 1 to Leaf.Items.Count - 1 do
      if ShownIn(TDockItem(Leaf.Items[j]), Leaf) then
      begin
        Leaf.Active := j;
        Exit;
      end;
    for j := Old - 1 downto 0 do
      if ShownIn(TDockItem(Leaf.Items[j]), Leaf) then
      begin
        Leaf.Active := j;
        Exit;
      end;
  end;

begin
  if (Item = nil) or (Item.Leaf = nil) then
    Exit;
  Leaf := Item.Leaf;
  Z := ZoneOf(Leaf);
  if Z = nil then
    Exit;
  // the size it has docked, slid out it has the grip beside it
  Size := 0;
  if Assigned(Leaf.Pane) then
    if SideIsWidth(Z.Side) then
      Size := Leaf.Pane.Width
    else
      Size := Leaf.Pane.Height;
  Inc(Size, GRIP);
  if Size < MIN_FLY then
    Size := Z.Size;
  Inc(FNextGroup);
  G := FNextGroup;
  L := TList.Create;
  BeginChange;
  try
    if All then
      L.Assign(Leaf.Items)
    else
      L.Add(Item);
    for i := 0 to L.Count - 1 do
    begin
      It := TDockItem(L[i]);
      if (It.Form = nil) or Assigned(It.AutoPane) then
        Continue;
      MakeAuto(It, Z.Side, Size, G);
      // stays in Items: the leaf keeps its place
      It.Home := Leaf;
    end;
    if not All and (Leaf.Active = Leaf.Items.IndexOf(Item)) then
      NextTab;
    Relayout;
  finally
    L.Free;
    EndChange;
  end;
  UpdateStrips;
end;

procedure TTHDockManager.PinItem(Item: TDockItem; All: Boolean);
var
  It: TDockItem;
  Leaf: TTHDockNode;
  L: TList;
  i: Integer;
  Side: TDockSide;
  Z: TTHDockZone;
  R: TRect;
begin
  if (Item = nil) or (Item.AutoPane = nil) then
    Exit;
  HideFly;
  Side := Item.AutoSide;
  L := TList.Create;
  BeginChange;
  try
    GroupOf(Item, L);
    Leaf := Item.Home;
    if Leaf <> nil then
    begin
      // sized while it was slid out: the zone, if it goes over all of it and
      // nothing is open at the place
      Z := FZones[Side];
      R := Z.RectOf(Leaf, Rect(0, 0, Z.Size - GRIP, Z.Size - GRIP));
      if Item.AutoSized and not Leaf.IsOpen and (SideLen(Side, R) = Z.Size - GRIP) then
        Z.Size := Item.AutoSize;
    end
    else
    begin
      Leaf := TTHDockNode.Create(True);
      // the size it had slid out
      if SideIsWidth(Side) then
        Item.Form.Width := Item.AutoSize
      else
        Item.Form.Height := Item.AutoSize;
      InsertAtEdge(Side, Leaf, Item.Form);
      // the place of all that were hidden with it
      for i := 0 to L.Count - 1 do
      begin
        It := TDockItem(L[i]);
        if It.Home = nil then
        begin
          Leaf.Items.Add(It);
          It.Home := Leaf;
        end;
      end;
    end;
    for i := 0 to L.Count - 1 do
    begin
      It := TDockItem(L[i]);
      if (It <> Item) and not All then
        Continue;
      if It.Home <> Leaf then
      begin
        DropHome(It);
        Leaf.Items.Add(It);
      end;
      It.Home := nil;
      Attach(It, Leaf);
      ClearAuto(It);
    end;
    Leaf.Active := Leaf.Items.IndexOf(Item);
    Relayout;
    if Assigned(Leaf.Pane) then
      Leaf.Pane.ArrangeForms;
  finally
    L.Free;
    EndChange;
  end;
  UpdateStrips;
end;

procedure TTHDockManager.AutoHide(F: TForm);
begin
  HideItem(ItemOf(F), False);
end;

procedure TTHDockManager.AutoHideGroup(F: TForm);
begin
  HideItem(ItemOf(F), True);
end;

procedure TTHDockManager.PinBack(F: TForm);
begin
  PinItem(ItemOf(F), False);
end;

procedure TTHDockManager.PinGroup(F: TForm);
begin
  PinItem(ItemOf(F), True);
end;

function TTHDockManager.StripRect(F: TForm): TRect;
var
  Item: TDockItem;
begin
  Result := Rect(0, 0, 0, 0);
  Item := ItemOf(F);
  if (Item = nil) or (Item.AutoPane = nil) then
    Exit;
  Result := FStrips[Item.AutoSide].TabRect(Item);
  if not IsRectEmpty(Result) then
    OffsetRect(Result, FStrips[Item.AutoSide].Left, FStrips[Item.AutoSide].Top);
end;

procedure TTHDockManager.AsyncPin(Data: PtrInt);
var
  Item: TDockItem;
begin
  Item := TDockItem(Data);
  if (FItems.IndexOf(Item) < 0) or (Item.Form = nil) then
    Exit;
  if Assigned(Item.AutoPane) then
    PinItem(Item, False)
  else
    HideItem(Item, False);
end;

procedure TTHDockManager.AsyncPinGroup(Data: PtrInt);
var
  Item: TDockItem;
begin
  Item := TDockItem(Data);
  if (FItems.IndexOf(Item) < 0) or (Item.Form = nil) then
    Exit;
  if Assigned(Item.AutoPane) then
    PinItem(Item, True)
  else
    HideItem(Item, True);
end;

function TTHDockManager.FlyRect(Item: TDockItem): TRect;
var
  A, R: TRect;
  Sz, Max: Integer;
  Sd: TDockSide;
begin
  // the whole docking area (workspace and all zones, as in visual studio), in
  // client coordinates of the main window; with everything docked the
  // workspace may have no room left
  A := Rect(0, 0, 0, 0);
  if Assigned(FHost) and FHost.HandleAllocated then
  begin
    if (FHost.ClientHandle <> 0) and IsWindowVisible(FHost.ClientHandle) then
    begin
      GetWindowRect(FHost.ClientHandle, R);
      R.TopLeft := FHost.ScreenToClient(R.TopLeft);
      R.BottomRight := FHost.ScreenToClient(R.BottomRight);
      if not IsRectEmpty(R) then
        A := R;
    end
    else if FHost.ClientHandle = 0 then
      A := FHost.ClientRect;
    for Sd := Low(TDockSide) to High(TDockSide) do
      if FZones[Sd].Visible then
      begin
        R := FZones[Sd].BoundsRect;
        if IsRectEmpty(A) then
          A := R
        else
          UnionRect(A, A, R);
      end;
    if IsRectEmpty(A) then
      A := FHost.ClientRect;
  end;
  // not over the strips
  for Sd := Low(TDockSide) to High(TDockSide) do
    if FStrips[Sd].Visible then
      A := ClipOuter(Sd, A, FStrips[Sd].BoundsRect);
  Result := A;
  if Item = nil then
    Exit;
  Sz := Item.AutoSize;
  Max := SideLen(Item.AutoSide, A) - 80;
  if Sz > Max then
    Sz := Max;
  if Sz < MIN_FLY then
    Sz := MIN_FLY;
  Sz := Min(Sz, SideLen(Item.AutoSide, A));
  Result := OuterPart(Item.AutoSide, HomeRect(Item, A), Sz);
end;

{ Area is the docking area; the result goes from the edge of the side to the
  opposite one, along the edge it is the place of the window }
function TTHDockManager.HomeRect(Item: TDockItem; const Area: TRect; Hidden: Boolean): TRect;
var
  Z: TTHDockZone;
  R: TRect;
  S: TDockSide;
begin
  Result := Area;
  if Item.Home = nil then
    Exit;
  Z := ZoneOf(Item.Home);
  if Z = nil then
    Exit;
  if Z.Visible then
    R := Z.BoundsRect
  else
  begin
    // the zones at the top and at the bottom go over the whole width
    R := Area;
    if SideIsWidth(Z.Side) then
      for S := Low(TDockSide) to High(TDockSide) do
        if FZones[S].Visible and not SideIsWidth(S) then
          R := ClipOuter(S, R, FZones[S].BoundsRect);
  end;
  if Hidden then
    R := Z.RectOf(Item.Home, R, True)
  else
    R := Z.CoverRect(Item.Home, R);
  if SideIsWidth(Z.Side) then
  begin
    Result.Top := R.Top;
    Result.Bottom := R.Bottom;
  end
  else
  begin
    Result.Left := R.Left;
    Result.Right := R.Right;
  end;
end;

{ the slid out pane and its grip at their place, above the workspace }
procedure TTHDockManager.PlaceFly;
var
  R, PR, GR: TRect;
  P: TTHDockPane;
begin
  if (FFly = nil) or (FFly.AutoPane = nil) then
    Exit;
  P := FFly.AutoPane;
  R := FlyRect(FFly);
  // the grip at the inner side of the pane
  PR := WithoutInnerEdge(FFly.AutoSide, R, GRIP);
  GR := InnerEdge(FFly.AutoSide, R, GRIP);
  if SideIsWidth(FFly.AutoSide) then
    FGrip.Cursor := crSizeWE
  else
    FGrip.Cursor := crSizeNS;
  if not EqualRect(P.BoundsRect, PR) then
    P.BoundsRect := PR;
  if not EqualRect(FGrip.BoundsRect, GR) then
    FGrip.BoundsRect := GR;
end;

procedure TTHDockManager.ShowFly(F: TForm; Focus: Boolean);
var
  Item: TDockItem;
  P: TTHDockPane;
  St: LONG_PTR;
  Sd: TDockSide;
begin
  Item := ItemOf(F);
  if (Item = nil) or (Item.AutoPane = nil) or (F = nil) or not F.Visible or
    (FHost = nil) then
    Exit;
  if FFly <> Item then
    HideFly;
  FFly := Item;
  P := Item.AutoPane;
  // the workspace and the zones must not paint over the pane
  if FHost.HandleAllocated and (FHost.ClientHandle <> 0) then
  begin
    St := GetWindowLongPtr(FHost.ClientHandle, GWL_STYLE);
    if St and WS_CLIPSIBLINGS = 0 then
      SetWindowLongPtr(FHost.ClientHandle, GWL_STYLE, St or WS_CLIPSIBLINGS);
  end;
  for Sd := Low(TDockSide) to High(TDockSide) do
    if FZones[Sd].HandleAllocated then
    begin
      St := GetWindowLongPtr(FZones[Sd].Handle, GWL_STYLE);
      if St and WS_CLIPSIBLINGS = 0 then
        SetWindowLongPtr(FZones[Sd].Handle, GWL_STYLE, St or WS_CLIPSIBLINGS);
    end;
  PlaceFly;
  // only the first time through the lcl: after that the pane is hidden and
  // shown by windows alone, so the form keeps Showing and gets no OnHide and
  // OnShow on every slide (the structure viewer would run its script again,
  // the calculator would lose its input)
  if P.Visible and P.HandleAllocated then
    ShowWindow(P.Handle, SW_SHOWNA)
  else
    P.Visible := True;
  FGrip.Visible := True;
  P.BringToFront;
  FGrip.BringToFront;
  if P.HandleAllocated then
    SetWindowPos(P.Handle, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
  if FGrip.HandleAllocated then
    SetWindowPos(FGrip.Handle, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
  P.ArrangeForms;
  FFlyFocus := False;
  FFlyLeft := 0;
  // after the click that slid it out: the focus moves in (FlyTimer sees it)
  if Focus then
    Application.QueueAsyncCall(AsyncFlyFocus, PtrInt(Item));
  FTimer.Enabled := True;
  FStrips[Item.AutoSide].Invalidate;
end;

procedure TTHDockManager.AsyncFlyFocus(Data: PtrInt);
var
  F: TForm;
  C: TWinControl;
  H: HWND;
begin
  if (FFly = nil) or (TDockItem(Data) <> FFly) or (FFly.Form = nil) then
    Exit;
  F := FFly.Form;
  // an embedded form takes no focus itself: its control does
  C := F.ActiveControl;
  if Assigned(C) and C.CanFocus then
    C.SetFocus
  else
    F.SelectNext(nil, True, True);
  H := GetFocus;
  if F.HandleAllocated and not ((H = F.Handle) or IsChild(F.Handle, H)) then
    Windows.SetFocus(F.Handle);
end;

procedure TTHDockManager.HideFly;
var
  It: TDockItem;
  P: TTHDockPane;
  H: HWND;
begin
  It := FFly;
  if It = nil then
    Exit;
  FFly := nil;
  if Assigned(FGrip) then
    FGrip.Visible := False;
  P := It.AutoPane;
  if Assigned(P) then
  begin
    // the focus out of the pane first: to the editor
    H := GetFocus;
    if P.HandleAllocated and (H <> 0) and ((H = P.Handle) or IsChild(P.Handle, H)) and
      Assigned(FHost) and Assigned(FHost.ActiveMDIChild) and FHost.ActiveMDIChild.CanFocus then
      FHost.ActiveMDIChild.SetFocus;
    // see ShowFly: the lcl still counts the pane as visible
    if P.HandleAllocated then
      ShowWindow(P.Handle, SW_HIDE)
    else
      P.Visible := False;
  end;
  if Assigned(FStrips[It.AutoSide]) then
    FStrips[It.AutoSide].Invalidate;
end;

{ the strips and the slid out pane: hover over a tab slides it out, the pane
  goes back when the mouse is away from it and it has not the focus, or when
  it had the focus and lost it }
procedure TTHDockManager.FlyTimer(Sender: TObject);
var
  S: TDockSide;
  St: TTHDockStrip;
  P: TTHDockPane;
  Pt: TPoint;
  R: TRect;
  H: HWND;
  Inside, Over, Any: Boolean;
begin
  if FHost = nil then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  Any := False;
  // hovering over a tab of a strip
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    St := FStrips[S];
    if not St.Visible then
      Continue;
    Any := True;
    if Assigned(St.FHot) and (St.FHot <> FFly) and (GetTickCount64 - St.FHotSince > 400) and
      (GetCapture = 0) and not FFlyFocus then
      ShowFly(St.FHot.Form, False);
  end;
  if (FFly = nil) or (FFly.AutoPane = nil) then
  begin
    FTimer.Enabled := Any;
    Exit;
  end;
  P := FFly.AutoPane;
  PlaceFly;
  H := GetFocus;
  Inside := P.HandleAllocated and (H <> 0) and ((H = P.Handle) or IsChild(P.Handle, H) or
    (FGrip.HandleAllocated and (H = FGrip.Handle)));
  GetCursorPos(Pt);
  Over := False;
  if P.HandleAllocated then
  begin
    GetWindowRect(P.Handle, R);
    Over := PtInRect(R, Pt);
  end;
  if not Over and FGrip.HandleAllocated then
  begin
    GetWindowRect(FGrip.Handle, R);
    Over := PtInRect(R, Pt);
  end;
  St := FStrips[FFly.AutoSide];
  if not Over and St.HandleAllocated then
  begin
    GetWindowRect(St.Handle, R);
    Over := PtInRect(R, Pt);
  end;
  if Inside then
  begin
    FFlyFocus := True;
    FFlyLeft := 0;
    Exit;
  end;
  // a menu of the pane, a drag: it stays
  if GetCapture <> 0 then
    Exit;
  if FFlyFocus then
  begin
    // the focus went elsewhere: back at once
    if not Over or (GetKeyState(VK_LBUTTON) >= 0) then
      HideFly;
    Exit;
  end;
  if Over then
    FFlyLeft := 0
  else if FFlyLeft = 0 then
    FFlyLeft := GetTickCount64
  else if GetTickCount64 - FFlyLeft > 600 then
    HideFly;
end;

procedure TTHDockManager.TitleChanged(F: TForm);
var
  i: Integer;
  It: TDockItem;
  S: TDockSide;
begin
  if FHost = nil then
    Exit;
  for i := 0 to FItems.Count - 1 do
  begin
    It := TDockItem(FItems[i]);
    if It.Form <> F then
      Continue;
    if Assigned(It.Leaf) and Assigned(It.Leaf.Pane) then
      It.Leaf.Pane.Invalidate;
    if Assigned(It.AutoPane) then
    begin
      It.AutoPane.Invalidate;
      for S := Low(TDockSide) to High(TDockSide) do
        FStrips[S].Invalidate;
    end;
  end;
end;

procedure TTHDockManager.UpdateStrips;
var
  S: TDockSide;
  St: TTHDockStrip;
  L: TList;
  Vis, Changed, Any: Boolean;
begin
  if FHost = nil then
    Exit;
  Changed := False;
  Any := False;
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    St := FStrips[S];
    L := St.Items;
    try
      Vis := L.Count > 0;
    finally
      L.Free;
    end;
    Any := Any or Vis;
    if Vis <> St.Visible then
    begin
      // outside the zones of the side, inside the other bars
      if Vis then
        case S of
          dsLeft: St.Left := -100;
          dsRight: St.Left := FHost.ClientWidth + 100;
          dsTop:
            if FZones[dsTop].Visible then
              St.Top := FZones[dsTop].Top - 1
            else if Assigned(FTopBelow) then
              St.Top := FTopBelow.Top - 2
            else
              St.Top := -100;
          dsBottom:
            if Assigned(FBottomAbove) and FBottomAbove.Visible then
              St.Top := FBottomAbove.Top - 1
            else
              St.Top := FHost.ClientHeight + 100;
        end;
      St.Visible := Vis;
      Changed := True;
    end
    else if Vis then
      St.Invalidate;
  end;
  if Any then
    FTimer.Enabled := True;
  if Changed then
  begin
    FitZones;
    UpdateMdi;
  end;
end;

function TTHDockManager.CanDock(F: TForm): Boolean;
begin
  Result := Assigned(FHost) and FHost.HandleAllocated and Assigned(ItemOf(F));
end;

function TTHDockManager.ZoneOf(N: TTHDockNode): TTHDockZone;
var
  S: TDockSide;
begin
  Result := nil;
  while Assigned(N) and Assigned(N.Parent) do
    N := N.Parent;
  for S := Low(TDockSide) to High(TDockSide) do
    if Assigned(FZones[S]) and (FZones[S].Root = N) then
      Exit(FZones[S]);
end;

procedure TTHDockManager.ReplaceNode(Old, New: TTHDockNode);
var
  Z: TTHDockZone;
  P: TTHDockNode;
begin
  P := Old.Parent;
  New.Parent := P;
  if P = nil then
  begin
    Z := ZoneOf(Old);
    if Assigned(Z) then
      Z.Root := New;
  end
  else
    P.Children[P.Children.IndexOf(Old)] := New;
end;

procedure TTHDockManager.RemoveNode(N: TTHDockNode);
var
  P, C: TTHDockNode;
  Z: TTHDockZone;
begin
  P := N.Parent;
  if P = nil then
  begin
    Z := ZoneOf(N);
    if Assigned(Z) then
      Z.Root := nil;
  end
  else
  begin
    P.Children.Remove(N);
    // a split with one child left gives its place to the child
    if P.Children.Count = 1 then
    begin
      C := TTHDockNode(P.Children[0]);
      C.Weight := P.Weight;
      ReplaceNode(P, C);
      P.Free;
    end;
  end;
  if N.Pane <> nil then
  begin
    // freed later: until then it must not reach the node any more
    N.Pane.FLeaf := nil;
    N.Pane.Visible := False;
    Application.ReleaseComponent(N.Pane);
  end;
  N.Free;
end;

procedure TTHDockManager.Attach(Item: TDockItem; Leaf: TTHDockNode);
var
  F: TForm;
  Vis: Boolean;
  Z: TTHDockZone;
  R: TRect;
begin
  F := Item.Form;
  Inc(FUpdating);
  Inc(FMoving);
  try
    if Leaf.Pane = nil then
    begin
      Z := ZoneOf(Leaf);
      Leaf.Pane := TTHDockPane.Create(Z);
      Leaf.Pane.FManager := Self;
      Leaf.Pane.FLeaf := Leaf;
      Leaf.Pane.Visible := False;
      Leaf.Pane.Parent := Z;
    end;
    Vis := F.Visible;
    // floating until now: its place and frame for later
    if F.Parent = nil then
    begin
      // dropped from a drag: the place before it, not the one at the edge
      if (F = FDragForm) and (FDragStart.Right > FDragStart.Left) then
        Item.FloatRect := FDragStart
      else
        Item.FloatRect := F.BoundsRect;
      // never shown (the layout docks it at the start): the place it had
      // when it floated last, not the designed one
      if not F.Visible and Assigned(FOnStoredFloat) and
        FOnStoredFloat(F, R) and (R.Right > R.Left) and (R.Bottom > R.Top) then
        Item.FloatRect := R;
      Item.FloatBorder := F.BorderStyle;
      Item.FloatStyle := F.FormStyle;
    end;
    // into the hidden pane of an auto hidden window it stays visible: shown
    // again there it would not report it (the menu check of the window)
    if Leaf.Pane.FAuto then
      Vis := False;
    if Vis then
      F.Visible := False;
    F.FormStyle := fsNormal;
    F.BorderStyle := bsNone;
    // the place comes from the pane; poDefault would put a window created
    // later at the default place of windows, over the caption
    F.Position := poDesigned;
    F.Parent := Leaf.Pane;
    F.Align := alNone;
    Item.Leaf := Leaf;
    if Vis then
      F.Visible := True;
  finally
    Dec(FMoving);
    Dec(FUpdating);
  end;
end;

function TTHDockManager.Moving: Boolean;
begin
  Result := FMoving > 0;
end;

procedure TTHDockManager.Detach(Item: TDockItem);
var
  Leaf: TTHDockNode;
begin
  Leaf := Item.Leaf;
  if Leaf = nil then
    Exit;
  Item.Leaf := nil;
  LeaveLeaf(Item, Leaf);
end;

procedure TTHDockManager.DropHome(Item: TDockItem);
var
  Leaf: TTHDockNode;
begin
  Leaf := Item.Home;
  if Leaf = nil then
    Exit;
  Item.Home := nil;
  LeaveLeaf(Item, Leaf);
end;

procedure TTHDockManager.LeaveLeaf(Item: TDockItem; Leaf: TTHDockNode);
begin
  Leaf.Items.Remove(Item);
  if Leaf.Active >= Leaf.Items.Count then
    Leaf.Active := Leaf.Items.Count - 1;
  if Leaf.Items.Count = 0 then
    RemoveNode(Leaf);
end;

// the place of an auto hidden window is in N
function HasHomes(N: TTHDockNode): Boolean;
var
  i: Integer;
begin
  Result := False;
  if N.IsLeaf then
  begin
    for i := 0 to N.Items.Count - 1 do
      if TDockItem(N.Items[i]).Home = N then
        Exit(True);
  end
  else
    for i := 0 to N.Children.Count - 1 do
      if HasHomes(TTHDockNode(N.Children[i])) then
        Exit(True);
end;

procedure TTHDockManager.InsertAtEdge(Side: TDockSide; Leaf: TTHDockNode; Form: TForm);
var
  Z: TTHDockZone;
  Outer, First: Boolean;
  S, R: TTHDockNode;
  W, i: Integer;
  Sum: Double;
begin
  Z := FZones[Side];
  // a new column at the left/right edge, a new row at the top/bottom
  Outer := SideIsWidth(Side);
  First := SideIsFirst(Side);
  if Outer then
    W := Form.Width
  else
    W := Form.Height;
  if W < 160 then
    W := 160;
  if W > 400 then
    W := 400;
  R := Z.Root;
  if (R = nil) or not R.IsOpen then
  begin
    // an empty zone (or one with closed windows only)
    if R = nil then
      Z.Root := Leaf
    else
    begin
      S := TTHDockNode.Create(False);
      S.Horizontal := Outer;
      ReplaceNode(R, S);
      // auto hidden ones come back beside it
      if HasHomes(R) then
        R.Weight := Z.Size / W
      else
        R.Weight := 0.0001;
      Leaf.Weight := 1;
      if First then
      begin
        S.Children.Add(Leaf);
        S.Children.Add(R);
      end
      else
      begin
        S.Children.Add(R);
        S.Children.Add(Leaf);
      end;
      Leaf.Parent := S;
      R.Parent := S;
    end;
    Z.Size := W;
    Exit;
  end;
  if not R.IsLeaf and (R.Horizontal = Outer) then
  begin
    Sum := 0;
    for i := 0 to R.Children.Count - 1 do
      Sum := Sum + TTHDockNode(R.Children[i]).Weight;
    Leaf.Weight := Sum * W / Z.Size;
    Leaf.Parent := R;
    if First then
      R.Children.Insert(0, Leaf)
    else
      R.Children.Add(Leaf);
  end
  else
  begin
    S := TTHDockNode.Create(False);
    S.Horizontal := Outer;
    ReplaceNode(R, S);
    R.Weight := Z.Size;
    Leaf.Weight := W;
    if First then
    begin
      S.Children.Add(Leaf);
      S.Children.Add(R);
    end
    else
    begin
      S.Children.Add(R);
      S.Children.Add(Leaf);
    end;
    Leaf.Parent := S;
    R.Parent := S;
  end;
  Z.Size := Z.Size + W + GAP;
end;

procedure TTHDockManager.SplitLeaf(Target, Leaf: TTHDockNode; Drop: TDockDrop);
var
  Horz, First: Boolean;
  P, S: TTHDockNode;
  Idx: Integer;
begin
  Horz := Drop in [ddLeft, ddRight];
  First := Drop in [ddLeft, ddTop];
  P := Target.Parent;
  if Assigned(P) and (P.Horizontal = Horz) then
  begin
    Idx := P.Children.IndexOf(Target);
    Target.Weight := Target.Weight / 2;
    Leaf.Weight := Target.Weight;
    Leaf.Parent := P;
    if First then
      P.Children.Insert(Idx, Leaf)
    else
      P.Children.Insert(Idx + 1, Leaf);
  end
  else
  begin
    S := TTHDockNode.Create(False);
    S.Horizontal := Horz;
    S.Weight := Target.Weight;
    ReplaceNode(Target, S);
    Target.Weight := 1;
    Leaf.Weight := 1;
    if First then
    begin
      S.Children.Add(Leaf);
      S.Children.Add(Target);
    end
    else
    begin
      S.Children.Add(Target);
      S.Children.Add(Leaf);
    end;
    Target.Parent := S;
    Leaf.Parent := S;
  end;
end;

procedure TTHDockManager.DockForm(F: TForm; Drop: TDockDrop; Target: TTHDockNode);
var
  Item: TDockItem;
  Leaf: TTHDockNode;
  WasAuto: Boolean;
begin
  Item := ItemOf(F);
  if (Item = nil) or (Drop = ddNone) then
    Exit;
  if (Drop in [ddLeft..ddTab]) and ((Target = nil) or not Target.IsLeaf) then
    Exit;
  // docked already: out of its place first (not into its own leaf)
  if Assigned(Item.Leaf) and (Target = Item.Leaf) and (Item.Leaf.Items.Count = 1) then
    Exit;
  WasAuto := Assigned(Item.AutoPane);
  if WasAuto and (FFly = Item) then
    HideFly;
  BeginChange;
  try
  DropHome(Item);
  if Assigned(Item.Leaf) then
    Detach(Item);
  if Drop = ddTab then
  begin
    Target.Items.Add(Item);
    Attach(Item, Target);
    // the dropped one in front (set after attaching, which shows it)
    Target.Active := Target.Items.IndexOf(Item);
    if Assigned(Target.Pane) then
      Target.Pane.ArrangeForms;
  end
  else
  begin
    Leaf := TTHDockNode.Create(True);
    Leaf.Items.Add(Item);
    if Drop in [ddEdgeLeft..ddEdgeBottom] then
      InsertAtEdge(DropSide(Drop), Leaf, F)
    else
      SplitLeaf(Target, Leaf, Drop);
    Attach(Item, Leaf);
  end;
  // out of its strip (the window is in the new pane now)
  if WasAuto then
    ClearAuto(Item);
  Relayout;
  finally
    EndChange;
  end;
  if F.Visible and F.CanFocus then
    F.SetFocus;
end;

procedure TTHDockManager.FloatForm(F: TForm; const R: TRect);
var
  Item: TDockItem;
  Vis: Boolean;
begin
  Item := ItemOf(F);
  if (Item = nil) or ((Item.Leaf = nil) and (Item.AutoPane = nil)) then
    Exit;
  if FFly = Item then
    HideFly;
  Inc(FMoving);
  try
    BeginChange;
    try
      Inc(FUpdating);
      try
        Vis := F.Visible;
        if Vis then
          F.Visible := False;
        if Assigned(Item.Leaf) then
          Detach(Item);
        F.Parent := nil;
        ClearAuto(Item);
        F.BorderStyle := Item.FloatBorder;
        F.FormStyle := Item.FloatStyle;
        F.BoundsRect := R;
        Item.FloatRect := R;
      finally
        Dec(FUpdating);
      end;
      Relayout;
    finally
      EndChange;
    end;
    if Vis then
    begin
      F.Show;
      // the place of the drag, its floating size (not the one of the dock,
      // nor the one stored for the window), all of it on the screen
      F.BoundsRect := R;
      F.MakeFullyVisible(nil, True);
    end;
  finally
    Dec(FMoving);
  end;
end;

procedure TTHDockManager.AsyncFloat(Data: PtrInt);
var
  Item: TDockItem;
  R: TRect;
begin
  Item := TDockItem(Data);
  if FItems.IndexOf(Item) < 0 then
    Exit;
  R := Item.FloatRect;
  if (R.Right <= R.Left) or (R.Bottom <= R.Top) then
    R := Rect(100, 100, 400, 400);
  FloatForm(Item.Form, R);
end;

procedure TTHDockManager.DragOut(Item: TDockItem);
var
  P: TPoint;
  R: TRect;
  W, H: Integer;
begin
  P := Mouse.CursorPos;
  W := Item.FloatRect.Right - Item.FloatRect.Left;
  H := Item.FloatRect.Bottom - Item.FloatRect.Top;
  if W < 120 then
    W := 300;
  if H < 80 then
    H := 300;
  // the mouse holds the window at its caption
  R := Rect(P.X - W div 3, P.Y - 10, P.X - W div 3 + W, P.Y - 10 + H);
  FloatForm(Item.Form, R);
  if Item.Form.Visible and Item.Form.HandleAllocated and
    (GetKeyState(VK_LBUTTON) < 0) then
  begin
    ReleaseCapture;
    // the move of windows, the button still down: the guides come with it
    PostMessage(Item.Form.Handle, WM_SYSCOMMAND, SC_MOVE or HTCAPTION,
      MakeLParam(Word(P.X), Word(P.Y)));
  end;
end;

procedure TTHDockManager.AsyncDragOut(Data: PtrInt);
begin
  if FItems.IndexOf(Pointer(Data)) >= 0 then
    DragOut(TDockItem(Data));
end;

procedure TTHDockManager.FormVisibleChanged(F: TForm);
var
  Item: TDockItem;
begin
  if FUpdating > 0 then
    Exit;
  Item := ItemOf(F);
  if Assigned(Item) and Assigned(Item.AutoPane) then
  begin
    // auto hidden: its tab in the strip; shown again, it slides out
    if not F.Visible and (FFly = Item) then
      HideFly;
    UpdateStrips;
    // the slid out pane may have got or lost a tab
    if Assigned(FFly) then
      FFly.AutoPane.ArrangeForms;
    if F.Visible and not FRestoring then
      ShowFly(F, True);
    Exit;
  end;
  if (Item = nil) or (Item.Leaf = nil) then
    Exit;
  // shown again (menu, shortcut): its tab in front, and room again if its
  // place has kept (almost) no share while it was closed
  if F.Visible and not FRestoring then
  begin
    Item.Leaf.Active := Item.Leaf.Items.IndexOf(Item);
    GiveRoom(Item.Leaf);
  end;
  Relayout;
  if F.Visible and Assigned(Item.Leaf.Pane) then
    Item.Leaf.Pane.ArrangeForms;
end;

procedure TTHDockManager.ShowForm(F: TForm);
var
  Item: TDockItem;
begin
  if not F.Visible then
  begin
    F.Visible := True;
    Exit;
  end;
  Item := ItemOf(F);
  if Assigned(Item) and (Assigned(Item.AutoPane) or Assigned(Item.Leaf)) then
    FormVisibleChanged(F)
  else if F.HandleAllocated then
    SetWindowPos(F.Handle, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
end;

{ a node shown again gets at least the average share of the open parts beside
  it, up through its parents (they may have been closed as a whole) }
procedure TTHDockManager.GiveRoom(N: TTHDockNode);
var
  P, C: TTHDockNode;
  i, Cnt: Integer;
  Sum: Double;
begin
  while Assigned(N) and Assigned(N.Parent) do
  begin
    P := N.Parent;
    Sum := 0;
    Cnt := 0;
    for i := 0 to P.Children.Count - 1 do
    begin
      C := TTHDockNode(P.Children[i]);
      if (C <> N) and C.IsOpen then
      begin
        Sum := Sum + C.Weight;
        Inc(Cnt);
      end;
    end;
    if (Cnt > 0) and (N.Weight < Sum / Cnt / 2) then
      N.Weight := Sum / Cnt;
    N := P;
  end;
end;

procedure TTHDockManager.BeginChange;
begin
  if not FLocked and Assigned(FHost) and FHost.HandleAllocated and
    IsWindowVisible(FHost.Handle) then
  begin
    FLocked := True;
    SendMessage(FHost.Handle, WM_SETREDRAW, 0, 0);
  end;
end;

{ WM_SETREDRAW 0 takes WS_VISIBLE away for the time: the window counts as
  hidden then, the own flag says whether it was locked }
procedure TTHDockManager.EndChange;
begin
  if FLocked then
  begin
    FLocked := False;
    SendMessage(FHost.Handle, WM_SETREDRAW, 1, 0);
    RedrawWindow(FHost.Handle, nil, 0, RDW_ERASE or RDW_FRAME or RDW_INVALIDATE or
      RDW_ALLCHILDREN or RDW_UPDATENOW);
  end;
end;

procedure TTHDockManager.UpdateMdi;
begin
  if Assigned(FHost) and FHost.HandleAllocated and (FHost.FormStyle = fsMDIForm) then
    Win32WidgetSet.UpdateMDIClientBounds;
end;

function TTHDockManager.ZoneRoom(A, B: TDockSide): Integer;
var
  i: Integer;
  C: TControl;
begin
  Result := SideLen(A, FHost.ClientRect);
  for i := 0 to FHost.ControlCount - 1 do
  begin
    C := FHost.Controls[i];
    if C.Visible and (C.Align in [DOCK_ALIGN[A], DOCK_ALIGN[B]]) and
      not (C is TTHDockZone) then
      Dec(Result, SideLen(A, Rect(0, 0, C.Width, C.Height)));
  end;
  Result := Max(Result, 0);
end;

function TTHDockManager.FreeRoom(Side: TDockSide): Integer;
var
  Other: TDockSide;
begin
  case Side of
    dsLeft: Other := dsRight;
    dsRight: Other := dsLeft;
    dsTop: Other := dsBottom;
  else
    Other := dsTop;
  end;
  Result := ZoneRoom(Side, Other) - FZones[Side].Extent;
  if FZones[Other].Visible then
    Dec(Result, FZones[Other].Extent);
  Result := Max(Result, 0);
end;

{ the zones as large as wanted; without the room for it the workspace gives way
  first, then they share what is left }
procedure TTHDockManager.FitZones;

  procedure Fit(A, B: TDockSide);
  var
    Room, WantA, WantB: Int64;
  begin
    Room := ZoneRoom(A, B);
    WantA := 0;
    WantB := 0;
    if FZones[A].Visible then
      WantA := FZones[A].Size;
    if FZones[B].Visible then
      WantB := FZones[B].Size;
    if WantA + WantB > Room then
    begin
      WantA := Room * WantA div (WantA + WantB);
      WantB := Room - WantA;
    end;
    // the one that gets smaller first
    if FZones[B].Visible and (WantB < FZones[B].Extent) then
      FZones[B].Extent := WantB;
    if FZones[A].Visible then
      FZones[A].Extent := WantA;
    if FZones[B].Visible then
      FZones[B].Extent := WantB;
  end;

begin
  if FHost = nil then
    Exit;
  Fit(dsLeft, dsRight);
  Fit(dsTop, dsBottom);
end;

{ the delayed OnResize of the lcl comes too late while the edge is dragged }
function HostSubclass(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  RefData: DWORD_PTR): LRESULT; stdcall;
var
  M: TTHDockManager;
begin
  try
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@HostSubclass), Id);
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    M := TTHDockManager(RefData);
    if (Msg = WM_SIZE) and (WP <> SIZE_MINIMIZED) and Assigned(M.FHost) then
    begin
      M.FitZones;
      M.UpdateMdi;
    end;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure TTHDockManager.WatchHost;
begin
  // again after the window was made anew; the same one only once
  if FHost.HandleAllocated then
    SetWindowSubclass(FHost.Handle, SUBCLASSPROC(@HostSubclass), 1, DWORD_PTR(Self));
end;

procedure TTHDockManager.Relayout;
var
  S: TDockSide;
  Z: TTHDockZone;
  Vis, Changed: Boolean;
begin
  if FHost = nil then
    Exit;
  WatchHost;
  Changed := False;
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    Z := FZones[S];
    Vis := Assigned(Z.Root) and Z.Root.IsOpen;
    if Vis <> Z.Visible then
    begin
      // the order among the other bars of the same side
      if Vis and (S = dsTop) and Assigned(FTopBelow) then
        Z.Top := FTopBelow.Top - 1
      else if Vis and (S = dsBottom) and Assigned(FBottomAbove) then
        Z.Top := FBottomAbove.Top - Z.Height - 1
      else if Vis and (S = dsLeft) then
        Z.Left := STRIP_W
      else if Vis and (S = dsRight) then
        Z.Left := FHost.ClientWidth - STRIP_W - Z.Width;
      Z.Visible := Vis;
      if Vis and (S = dsBottom) and Assigned(FBottomAbove) and FBottomAbove.Visible then
        FBottomAbove.Top := Z.Top + Z.Height + 1;
      Changed := True;
    end;
  end;
  FitZones;
  for S := Low(TDockSide) to High(TDockSide) do
    if FZones[S].Visible then
      FZones[S].Layout;
  if Changed then
    UpdateMdi;
  UpdateStrips;
end;

function TTHDockManager.DockArea: TRect;
var
  S: TDockSide;
  R: TRect;
begin
  Result := Rect(0, 0, 0, 0);
  if (FHost = nil) or not FHost.HandleAllocated then
    Exit;
  if FHost.ClientHandle <> 0 then
    GetWindowRect(FHost.ClientHandle, Result)
  else
    GetWindowRect(FHost.Handle, Result);
  for S := Low(TDockSide) to High(TDockSide) do
    if FZones[S].Visible and FZones[S].HandleAllocated then
    begin
      GetWindowRect(FZones[S].Handle, R);
      UnionRect(Result, Result, R);
    end;
end;

function TTHDockManager.LeafAt(const P: TPoint): TTHDockNode;
var
  S: TDockSide;
  i: Integer;
  C: TControl;
  R: TRect;
begin
  Result := nil;
  for S := Low(TDockSide) to High(TDockSide) do
    if FZones[S].Visible then
      for i := 0 to FZones[S].ControlCount - 1 do
      begin
        C := FZones[S].Controls[i];
        if (C is TTHDockPane) and C.Visible and TTHDockPane(C).HandleAllocated then
        begin
          GetWindowRect(TTHDockPane(C).Handle, R);
          if PtInRect(R, P) then
            Exit(TTHDockPane(C).FLeaf);
        end;
      end;
end;

procedure TTHDockManager.ShowMark(D: TDockDrop; X, Y: Integer);
begin
  if FMarks[D] = 0 then
    FMarks[D] := CreateGuide(Rect(X, Y, X + MARK, Y + MARK), 235, Ord(D))
  else
    SetWindowPos(FMarks[D], HWND_TOPMOST, X, Y, 0, 0, SWP_NOSIZE or SWP_NOACTIVATE);
end;

procedure TTHDockManager.HideMark(D: TDockDrop);
begin
  if FMarks[D] <> 0 then
  begin
    DestroyWindow(FMarks[D]);
    FMarks[D] := 0;
  end;
end;

procedure TTHDockManager.HideGuides;
var
  D: TDockDrop;
begin
  for D := Low(TDockDrop) to High(TDockDrop) do
    HideMark(D);
  if FPreview <> 0 then
  begin
    DestroyWindow(FPreview);
    FPreview := 0;
  end;
  FCrossLeaf := nil;
end;

function TTHDockManager.DropRect(D: TDockDrop): TRect;
var
  A, P: TRect;
  Sd: TDockSide;
  Len: Integer;
begin
  if D in [ddEdgeLeft..ddEdgeBottom] then
  begin
    // a quarter of the width at the left and right, a third of the height
    // at the top and bottom
    A := DockArea;
    Sd := DropSide(D);
    if SideIsWidth(Sd) then
      Len := SideLen(Sd, A) div 4
    else
      Len := SideLen(Sd, A) div 3;
    Exit(OuterPart(Sd, A, Len));
  end;
  if (FDropLeaf = nil) or (FDropLeaf.Pane = nil) then
    Exit(Rect(0, 0, 0, 0));
  GetWindowRect(FDropLeaf.Pane.Handle, P);
  // a half of the pane, or all of it as a tab
  if D in [ddLeft..ddBottom] then
  begin
    Sd := DropSide(D);
    Result := OuterPart(Sd, P, SideLen(Sd, P) div 2);
  end
  else
    Result := P;
end;

procedure TTHDockManager.DragMove(F: TForm);
var
  P, C: TPoint;
  A, R: TRect;
  L: TTHDockNode;
  D, Hot: TDockDrop;
  Data: PtrInt;
begin
  if not CanDock(F) then
    Exit;
  // the first move: the window is still where it floated
  if FDragForm <> F then
    FDragStart := F.BoundsRect;
  FDragForm := F;
  GetCursorPos(P);
  A := DockArea;
  if (A.Right <= A.Left) or (A.Bottom <= A.Top) then
    Exit;
  // the marks at the edges of the workspace
  ShowMark(ddEdgeLeft, A.Left + 8, (A.Top + A.Bottom - MARK) div 2);
  ShowMark(ddEdgeRight, A.Right - 8 - MARK, (A.Top + A.Bottom - MARK) div 2);
  ShowMark(ddEdgeTop, (A.Left + A.Right - MARK) div 2, A.Top + 8);
  ShowMark(ddEdgeBottom, (A.Left + A.Right - MARK) div 2, A.Bottom - 8 - MARK);
  // the cross over a docked window
  L := LeafAt(P);
  if L <> FCrossLeaf then
  begin
    for D := ddLeft to ddTab do
      HideMark(D);
    FCrossLeaf := L;
    if Assigned(L) then
    begin
      GetWindowRect(L.Pane.Handle, R);
      C := Point((R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2);
      ShowMark(ddTab, C.X - MARK div 2, C.Y - MARK div 2);
      ShowMark(ddLeft, C.X - MARK div 2 - MARK - 4, C.Y - MARK div 2);
      ShowMark(ddRight, C.X + MARK div 2 + 4, C.Y - MARK div 2);
      ShowMark(ddTop, C.X - MARK div 2, C.Y - MARK div 2 - MARK - 4);
      ShowMark(ddBottom, C.X - MARK div 2, C.Y + MARK div 2 + 4);
    end;
  end;
  // the mark under the mouse
  Hot := ddNone;
  for D := Low(TDockDrop) to High(TDockDrop) do
    if FMarks[D] <> 0 then
    begin
      GetWindowRect(FMarks[D], R);
      if PtInRect(R, P) then
        Hot := D;
    end;
  if Hot in [ddLeft..ddTab] then
    FDropLeaf := FCrossLeaf
  else
    FDropLeaf := nil;
  if Hot <> FDrop then
  begin
    for D := Low(TDockDrop) to High(TDockDrop) do
      if FMarks[D] <> 0 then
      begin
        Data := Ord(D);
        if D = Hot then
          Data := Data or $100;
        SetWindowLongPtr(FMarks[D], GWLP_USERDATA, Data);
        InvalidateRect(FMarks[D], nil, False);
      end;
    FDrop := Hot;
    R := Rect(0, 0, 0, 0);
    if Hot <> ddNone then
      R := DropRect(Hot);
    if (R.Right <= R.Left) or (R.Bottom <= R.Top) then
    begin
      if FPreview <> 0 then
        ShowWindow(FPreview, SW_HIDE);
    end
    else
    begin
      begin
        if FPreview = 0 then
          FPreview := CreateGuide(R, 70, 0)
        else
          MoveGuide(FPreview, R, 70);
        // the marks stay above the preview
        for D := Low(TDockDrop) to High(TDockDrop) do
          if FMarks[D] <> 0 then
            SetWindowPos(FMarks[D], HWND_TOPMOST, 0, 0, 0, 0,
              SWP_NOSIZE or SWP_NOMOVE or SWP_NOACTIVATE);
      end;
    end;
  end;
end;

procedure TTHDockManager.DragEnd(F: TForm);
var
  D: TDockDrop;
  L: TTHDockNode;
begin
  if FDragForm <> F then
    Exit;
  D := FDrop;
  L := FDropLeaf;
  HideGuides;
  FDrop := ddNone;
  FDropLeaf := nil;
  if D <> ddNone then
    DockForm(F, D, L);
  FDragForm := nil;
  FDragStart := Rect(0, 0, 0, 0);
end;

{ the layout as text: for each zone L240: (side, size in pixels) and its node, parted by |.
  a leaf is [Key,Key*] (* is the tab in front), a split H(share:node;...) side by side or
  V(...) one below the other }
function TTHDockManager.NodeText(N: TTHDockNode): string;
var
  i: Integer;
  Sum: Double;
begin
  if N.IsLeaf then
  begin
    Result := '[';
    for i := 0 to N.Items.Count - 1 do
    begin
      if i > 0 then
        Result := Result + ',';
      Result := Result + TDockItem(N.Items[i]).Key;
      if i = N.Active then
        Result := Result + '*';
    end;
    Result := Result + ']';
    Exit;
  end;
  if N.Horizontal then
    Result := 'H('
  else
    Result := 'V(';
  Sum := 0;
  for i := 0 to N.Children.Count - 1 do
    Sum := Sum + TTHDockNode(N.Children[i]).Weight;
  if Sum <= 0 then
    Sum := 1;
  for i := 0 to N.Children.Count - 1 do
  begin
    if i > 0 then
      Result := Result + ';';
    Result := Result + IntToStr(Round(TTHDockNode(N.Children[i]).Weight * 1000 / Sum)) +
      ':' + NodeText(TTHDockNode(N.Children[i]));
  end;
  Result := Result + ')';
end;

function TTHDockManager.SaveLayout: string;
var
  S: TDockSide;
  Done, L: TList;
  i, j: Integer;
  It, It2: TDockItem;
  Keys: string;
begin
  Result := '';
  if FHost = nil then
    Exit;
  for S := Low(TDockSide) to High(TDockSide) do
    if Assigned(FZones[S].Root) then
    begin
      if Result <> '' then
        Result := Result + '|';
      Result := Result + DOCK_SIDE_CHAR[S] + IntToStr(FZones[S].Size) + ':' + NodeText(FZones[S].Root);
    end;
  // the auto hidden windows, a group each: A<side><size>:[keys]
  Done := TList.Create;
  L := TList.Create;
  try
    for i := 0 to FItems.Count - 1 do
    begin
      It := TDockItem(FItems[i]);
      if (It.AutoPane = nil) or (Done.IndexOf(It) >= 0) then
        Continue;
      Keys := '';
      GroupOf(It, L);
      for j := 0 to L.Count - 1 do
      begin
        It2 := TDockItem(L[j]);
        if Keys <> '' then
          Keys := Keys + ',';
        Keys := Keys + It2.Key;
        Done.Add(It2);
      end;
      if Result <> '' then
        Result := Result + '|';
      Result := Result + 'A' + DOCK_SIDE_CHAR[It.AutoSide] + IntToStr(It.AutoSize) + ':[' + Keys + ']';
    end;
  finally
    L.Free;
    Done.Free;
  end;
end;

const
  // deeper splits are no layout of the program but a damaged text (and the
  // recursion of the readers must not run out of stack)
  MAX_DEPTH = 32;

{ S is written like SaveWindows does it; its windows need not be known }
function IsArrangement(const S: string): Boolean;
var
  P: Integer;

  function Skip(C: Char): Boolean;
  begin
    Result := (P <= Length(S)) and (S[P] = C);
    if Result then
      Inc(P);
  end;

  function SkipSide: Boolean;
  var
    C: Char;
  begin
    for C in DOCK_SIDE_CHAR do
      if Skip(C) then
        Exit(True);
    Result := False;
  end;

  function Number(Signed: Boolean; out V: Integer): Boolean;
  var
    St: Integer;
    V64: Int64;
  begin
    St := P;
    if Signed then
      Skip('-');
    while (P <= Length(S)) and (S[P] in ['0'..'9']) do
      Inc(P);
    // TryStrToInt cuts off what is too large
    Result := TryStrToInt64(Copy(S, St, P - St), V64) and (V64 >= Low(V)) and (V64 <= High(V));
    if Result then
      V := V64;
  end;

  function Key: Boolean;
  var
    St: Integer;
  begin
    St := P;
    while (P <= Length(S)) and (S[P] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
      Inc(P);
    Result := P > St;
  end;

  function Tabs: Boolean;
  begin
    if not Skip('[') then
      Exit(False);
    repeat
      if not Key then
        Exit(False);
      Skip('*');
    until not Skip(',');
    Result := Skip(']');
  end;

  function Node(Depth: Integer): Boolean;
  var
    V: Integer;
  begin
    if Depth > MAX_DEPTH then
      Exit(False);
    if not (Skip('H') or Skip('V')) then
      Exit(Tabs);
    if not Skip('(') then
      Exit(False);
    repeat
      if not (Number(False, V) and Skip(':') and Node(Depth + 1)) then
        Exit(False);
    until not Skip(';');
    Result := Skip(')');
  end;

  function Section: Boolean;
  var
    V: Integer;
  begin
    if Skip('A') then
      Result := SkipSide and Number(False, V) and Skip(':') and Tabs
    else
      Result := SkipSide and Number(False, V) and Skip(':') and Node(0);
  end;

  function OpenWindow: Boolean;
  var
    L, T, R, B: Integer;
  begin
    Result := Key;
    if Result and Skip(':') then
      Result := Number(True, L) and Skip(',') and Number(True, T) and Skip(',') and
        Number(True, R) and Skip(',') and Number(True, B) and (R > L) and (B > T);
  end;

begin
  Result := False;
  P := 1;
  if not Skip('#') then
  begin
    repeat
      if not Section then
        Exit;
    until not Skip('|');
    if not Skip('#') then
      Exit;
  end;
  if P <= Length(S) then
    repeat
      if not OpenWindow then
        Exit;
    until not Skip(';');
  Result := P > Length(S);
end;

{ R moved, and made smaller if need be, to be seen on the nearest screen. the
  lcl raises for places that do not fit into 16 bits }
function OnScreen(const R: TRect): TRect;
var
  A: TRect;
  W, H: Integer;
begin
  A := Screen.MonitorFromRect(R).WorkareaRect;
  W := Min(Int64(R.Right) - R.Left, A.Right - A.Left);
  H := Min(Int64(R.Bottom) - R.Top, A.Bottom - A.Top);
  Result.Left := Max(A.Left, Min(R.Left, A.Right - W));
  Result.Top := Max(A.Top, Min(R.Top, A.Bottom - H));
  Result.Right := Result.Left + W;
  Result.Bottom := Result.Top + H;
end;

procedure TTHDockManager.LoadLayout(const S: string);
var
  P: Integer;
  Auto: Boolean;
  // the windows of the section being read: a key named twice in it counts once
  Taken: TList;

  function ReadInt: Integer;
  var
    St: Integer;
  begin
    St := P;
    while (P <= Length(S)) and (S[P] in ['0'..'9']) do
      Inc(P);
    Result := StrToIntDef(Copy(S, St, P - St), 0);
  end;

  function Expect(C: Char): Boolean;
  begin
    Result := (P <= Length(S)) and (S[P] = C);
    if Result then
      Inc(P);
  end;

  { a node or nil; the leaves keep only known windows }
  function ReadNode(Depth: Integer): TTHDockNode;
  var
    N, C: TTHDockNode;
    Key: string;
    St, W: Integer;
    Act: Boolean;
    It: TDockItem;
    F: TForm;
  begin
    Result := nil;
    if P > Length(S) then
      Exit;
    if Depth > MAX_DEPTH then
    begin
      P := Length(S) + 1;
      Exit;
    end;
    if S[P] = '[' then
    begin
      Inc(P);
      N := TTHDockNode.Create(True);
      repeat
        St := P;
        while (P <= Length(S)) and not (S[P] in [',', ']', '*']) do
          Inc(P);
        Key := Copy(S, St, P - St);
        Act := Expect('*');
        // a window docked already (named twice) stays where it is
        It := FindKey(Key);
        // an auto hidden one is named at its place before
        if Assigned(It) and ((Assigned(It.Leaf) and not Auto) or Assigned(It.AutoPane) or
          (Taken.IndexOf(It) >= 0)) then
          It := nil;
        if Assigned(It) then
        begin
          F := It.Form;
          if Assigned(It.GetForm) then
            It.GetForm(F);
          if Assigned(F) then
          begin
            It.Form := F;
            Taken.Add(It);
            F.FreeNotification(FNotifier);
            if Act then
              N.Active := N.Items.Count;
            N.Items.Add(It);
          end;
        end;
      until not Expect(',');
      Expect(']');
      if N.Items.Count = 0 then
        N.Free
      else
        Result := N;
      Exit;
    end;
    if not (S[P] in ['H', 'V']) then
    begin
      P := Length(S) + 1;
      Exit;
    end;
    N := TTHDockNode.Create(False);
    N.Horizontal := S[P] = 'H';
    Inc(P);
    Expect('(');
    repeat
      W := ReadInt;
      Expect(':');
      C := ReadNode(Depth + 1);
      if Assigned(C) then
      begin
        C.Weight := W;
        C.Parent := N;
        N.Children.Add(C);
      end;
    until not Expect(';');
    Expect(')');
    if N.Children.Count = 0 then
      N.Free
    else if N.Children.Count = 1 then
    begin
      Result := TTHDockNode(N.Children[0]);
      Result.Parent := nil;
      N.Free;
    end
    else
      Result := N;
  end;

  procedure AttachAll(N: TTHDockNode);
  var
    i, Act: Integer;
  begin
    if N.IsLeaf then
    begin
      Act := N.Active;
      for i := 0 to N.Items.Count - 1 do
        Attach(TDockItem(N.Items[i]), N);
      N.Active := Act;
    end
    else
      for i := 0 to N.Children.Count - 1 do
        AttachAll(TTHDockNode(N.Children[i]));
  end;

  procedure FreeTree(N: TTHDockNode);
  var
    i: Integer;
  begin
    if not N.IsLeaf then
      for i := 0 to N.Children.Count - 1 do
        FreeTree(TTHDockNode(N.Children[i]));
    N.Free;
  end;

var
  Side: TDockSide;
  Sz, i: Integer;
  N, Leaf: TTHDockNode;
  Known: Boolean;
begin
  FLayoutRead := True;
  if FHost = nil then
    Exit;
  FRestoring := True;
  P := 1;
  Taken := TList.Create;
  try
    while P <= Length(S) do
    begin
      Taken.Clear;
      // A: a group of auto hidden windows
      Auto := S[P] = 'A';
      if Auto then
        Inc(P);
      if P > Length(S) then
        Break;
      Known := False;
      for Side := Low(TDockSide) to High(TDockSide) do
        if DOCK_SIDE_CHAR[Side] = S[P] then
        begin
          Known := True;
          Break;
        end;
      if not Known then
        Break;
      Inc(P);
      Sz := ReadInt;
      // larger than all screens: sums of sizes must not overflow
      if SideIsWidth(Side) then
        Sz := Min(Sz, Screen.DesktopWidth)
      else
        Sz := Min(Sz, Screen.DesktopHeight);
      Expect(':');
      N := ReadNode(0);
      if Auto then
      begin
        if Assigned(N) then
        begin
          if N.IsLeaf then
          begin
            Inc(FNextGroup);
            for i := 0 to N.Items.Count - 1 do
            begin
              Leaf := TDockItem(N.Items[i]).Leaf;
              // its place is at this edge only
              if (Leaf <> nil) and (ZoneOf(Leaf) <> FZones[Side]) then
              begin
                Detach(TDockItem(N.Items[i]));
                Leaf := nil;
              end;
              MakeAuto(TDockItem(N.Items[i]), Side, Sz, FNextGroup);
              TDockItem(N.Items[i]).Home := Leaf;
            end;
          end;
          FreeTree(N);
        end;
      end
      else if Assigned(N) and (FZones[Side].Root = nil) then
      begin
        FZones[Side].Root := N;
        if Sz > 0 then
          FZones[Side].Size := Sz;
        AttachAll(N);
      end
      else if Assigned(N) then
        // the edge has windows already: the section is dropped
        FreeTree(N);
      if not Expect('|') then
        Break;
    end;
  finally
    Taken.Free;
  end;
  Relayout;
end;

function TTHDockManager.SaveWindows: string;
var
  i: Integer;
  It: TDockItem;
  Sep: string;
begin
  Result := SaveLayout + '#';
  // binds the ones that never docked to their items
  for i := 0 to Screen.FormCount - 1 do
    ItemOf(Screen.Forms[i]);
  Sep := '';
  for i := 0 to FItems.Count - 1 do
  begin
    It := TDockItem(FItems[i]);
    if (It.Form = nil) or not It.Form.Visible then
      Continue;
    Result := Result + Sep + It.Key;
    if (It.Leaf = nil) and (It.AutoPane = nil) then
      with It.Form.BoundsRect do
        Result := Result + Format(':%d,%d,%d,%d', [Left, Top, Right, Bottom]);
    Sep := ';';
  end;
end;

function TTHDockManager.LoadWindows(const S: string): Boolean;
var
  Open: TStringList;   // key=left,top,right,bottom

  function IsOpen(It: TDockItem): Boolean;
  begin
    Result := (It.Key <> '') and (Open.IndexOfName(It.Key) >= 0);
  end;

  function PlaceIn(It: TDockItem; out R: TRect): Boolean;
  var
    A: TStringArray;
  begin
    A := Open.Values[It.Key].Split([',']);
    Result := (Length(A) = 4) and TryStrToInt(A[0], R.Left) and TryStrToInt(A[1], R.Top) and
      TryStrToInt(A[2], R.Right) and TryStrToInt(A[3], R.Bottom) and
      (R.Right > R.Left) and (R.Bottom > R.Top);
  end;

  // out of its pane, without a place yet; stays open for itself
  procedure Loosen(It: TDockItem);
  var
    F: TForm;
  begin
    F := It.Form;
    F.Visible := False;
    if Assigned(It.Leaf) then
      Detach(It);
    F.Parent := nil;
    ClearAuto(It);
    F.BorderStyle := It.FloatBorder;
    F.FormStyle := It.FloatStyle;
    F.BoundsRect := It.FloatRect;
  end;

var
  P, i: Integer;
  Part: string;
  It: TDockItem;
  R: TRect;
  F: TForm;
begin
  // all of it is checked before anything changes
  P := Pos('#', S);
  Result := Assigned(FHost) and IsArrangement(S);
  if not Result then
    Exit;
  // a floating window that is hidden while the main window paints not would
  // hand the activation to another program
  for i := 0 to Screen.FormCount - 1 do
    if (ItemOf(Screen.Forms[i]) <> nil) and Screen.Forms[i].HandleAllocated and
      (GetActiveWindow = Screen.Forms[i].Handle) then
      SetActiveWindow(FHost.Handle);
  Open := TStringList.Create;
  BeginChange;
  try
    Open.CaseSensitive := True;
    for Part in Copy(S, P + 1, MaxInt).Split([';']) do
    begin
      i := Pos(':', Part + ':');
      if i > 1 then
        Open.Add(Copy(Part, 1, i - 1) + '=' + Copy(Part, i + 1, MaxInt));
    end;
    HideFly;
    // closed as by the user
    for i := 0 to FItems.Count - 1 do
    begin
      It := TDockItem(FItems[i]);
      if Assigned(It.Form) and It.Form.Visible and not IsOpen(It) then
        It.Form.Visible := False;
    end;
    Inc(FMoving);
    Inc(FUpdating);
    try
      for i := 0 to FItems.Count - 1 do
      begin
        It := TDockItem(FItems[i]);
        if Assigned(It.Form) and (Assigned(It.Leaf) or Assigned(It.AutoPane)) then
          Loosen(It);
      end;
    finally
      Dec(FUpdating);
      Dec(FMoving);
    end;
    LoadLayout(Copy(S, 1, P - 1));
    try
      for i := 0 to FItems.Count - 1 do
      begin
        It := TDockItem(FItems[i]);
        if not IsOpen(It) then
          Continue;
        if (It.Form = nil) and Assigned(It.GetForm) then
        begin
          F := nil;
          It.GetForm(F);
          ItemOf(F);
        end;
        if It.Form = nil then
          Continue;
        It.Form.Visible := True;
        // after showing it: that loads the place it had last
        if (It.Leaf = nil) and (It.AutoPane = nil) and PlaceIn(It, R) then
        begin
          It.Form.BoundsRect := OnScreen(R);
          It.Form.MakeFullyVisible(nil, True);
        end;
      end;
    finally
      RestoreDone;
    end;
  finally
    EndChange;
    Open.Free;
  end;
  UpdateStrips;
end;

function TTHDockManager.LayoutPending: Boolean;
begin
  Result := not FLayoutRead;
end;

procedure TTHDockManager.RestoreDone;
var
  i: Integer;
  It: TDockItem;
begin
  FRestoring := False;
  Relayout;
  for i := 0 to FItems.Count - 1 do
  begin
    It := TDockItem(FItems[i]);
    if Assigned(It.Leaf) and Assigned(It.Leaf.Pane) then
      It.Leaf.Pane.ArrangeForms;
  end;
end;

procedure TTHDockManager.ReleaseAll;
var
  i: Integer;
  It: TDockItem;
  S: TDockSide;
begin
  Inc(FUpdating);
  try
    HideGuides;
    if Assigned(FTimer) then
      FTimer.Enabled := False;
    FFly := nil;
    for i := 0 to FItems.Count - 1 do
    begin
      It := TDockItem(FItems[i]);
      if (Assigned(It.Leaf) or Assigned(It.AutoPane)) and Assigned(It.Form) then
      begin
        It.Form.Visible := False;
        It.Form.Parent := nil;
      end;
    end;
  finally
    Dec(FUpdating);
  end;
  { the zones (with their panes), the strips, the sliding panes and the grip
    belong to the host, which may outlive the manager (a new start in the
    tests): they would paint and arrange for a freed one }
  RemoveThemeListener(DockThemeListener);
  Application.RemoveAsyncCalls(Self);
  FArmQueued := False;
  for i := 0 to FItems.Count - 1 do
  begin
    It := TDockItem(FItems[i]);
    It.Leaf := nil;
    It.Home := nil;
    FreeAndNil(It.AutoPane);
  end;
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FreeAndNil(FZones[S]);
    FreeAndNil(FStrips[S]);
  end;
  FreeAndNil(FGrip);
  if Assigned(FHost) and FHost.HandleAllocated then
    RemoveWindowSubclass(FHost.Handle, SUBCLASSPROC(@HostSubclass), 1);
  FHost := nil;
end;

{ the lcl passes no WM_MOVING and WM_EXITSIZEMOVE to the form: the window
  of a floating tool window is watched here }
function FloatSubclass(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  RefData: DWORD_PTR): LRESULT; stdcall;
var
  F: TForm;
begin
  try
    F := TForm(RefData);
    case Msg of
      WM_MOVING:
        if Assigned(GManager) and (F.Parent = nil) then
          GManager.DragMove(F);
      WM_EXITSIZEMOVE:
        if Assigned(GManager) and (F.Parent = nil) then
          GManager.DragEnd(F);
      WM_NCDESTROY:
        RemoveWindowSubclass(Wnd, SUBCLASSPROC(@FloatSubclass), Id);
    end;
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure TTHDockManager.AddSysMenu(F: TForm);
var
  M: HMENU;
begin
  if not F.HandleAllocated or (F.Parent <> nil) or (ItemOf(F) = nil) then
    Exit;
  SetWindowSubclass(F.Handle, SUBCLASSPROC(@FloatSubclass), 1, DWORD_PTR(F));
  M := GetSystemMenu(F.Handle, False);
  if (M = 0) or (GetMenuState(M, SC_DOCKLEFT, MF_BYCOMMAND) <> $FFFFFFFF) then
    Exit;
  AppendMenuW(M, MF_SEPARATOR, 0, nil);
  AppendMenuW(M, MF_STRING, SC_DOCKLEFT, PWideChar(UnicodeString(SDockLeft)));
  AppendMenuW(M, MF_STRING, SC_DOCKTOP, PWideChar(UnicodeString(SDockTop)));
  AppendMenuW(M, MF_STRING, SC_DOCKRIGHT, PWideChar(UnicodeString(SDockRight)));
  AppendMenuW(M, MF_STRING, SC_DOCKBOTTOM, PWideChar(UnicodeString(SDockBottom)));
end;

function TTHDockManager.SysCommand(F: TForm; Cmd: WPARAM): Boolean;
begin
  Result := True;
  case Cmd and $FFF0 of
    SC_DOCKLEFT: DockForm(F, ddEdgeLeft, nil);
    SC_DOCKTOP: DockForm(F, ddEdgeTop, nil);
    SC_DOCKRIGHT: DockForm(F, ddEdgeRight, nil);
    SC_DOCKBOTTOM: DockForm(F, ddEdgeBottom, nil);
  else
    Result := False;
  end;
end;

procedure TTHDockManager.ThemeChanged;
var
  S: TDockSide;
  i: Integer;
begin
  if FHost = nil then
    Exit;
  for i := 0 to FItems.Count - 1 do
    if Assigned(TDockItem(FItems[i]).AutoPane) then
    begin
      TDockItem(FItems[i]).AutoPane.Color := THTheme.Window;
      TDockItem(FItems[i]).AutoPane.Invalidate;
    end;
  FGrip.Invalidate;
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FStrips[S].Color := THTheme.Window;
    FStrips[S].Invalidate;
    FZones[S].Color := THTheme.Window;
    FZones[S].Invalidate;
    for i := 0 to FZones[S].ControlCount - 1 do
      if FZones[S].Controls[i] is TTHDockPane then
      begin
        TTHDockPane(FZones[S].Controls[i]).Color := THTheme.Window;
        FZones[S].Controls[i].Invalidate;
      end;
  end;
end;

finalization
  FreeAndNil(GManager);

end.
