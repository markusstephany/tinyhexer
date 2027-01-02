{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: what self drawn controls tell screen readers and ui automation.
  windows sees such a control as a window without a meaning; the object here
  (IAccessible, answer to WM_GETOBJECT) gives it a role, a state, a value, a
  default action and parts (the entries of a list, the keys of a key pad) that
  are no windows. the control describes all that in one method. everything else
  (place, focus, parent, child windows) comes from the standard object of
  windows for the window.
  the calls come in the main thread: it is a single threaded apartment, the lcl
  calls OleInitialize there when the program starts }

unit THAccessible;

{$MODE DELPHI}

interface

uses
  Windows, Classes, SysUtils, Controls;

const
  ROLE_SYSTEM_PANE = $10;
  ROLE_SYSTEM_GROUPING = $14;
  ROLE_SYSTEM_LIST = $21;
  ROLE_SYSTEM_LISTITEM = $22;
  ROLE_SYSTEM_PAGETAB = $25;
  ROLE_SYSTEM_STATICTEXT = $29;
  ROLE_SYSTEM_TEXT = $2A;
  ROLE_SYSTEM_PUSHBUTTON = $2B;
  ROLE_SYSTEM_COMBOBOX = $2E;
  ROLE_SYSTEM_PROGRESSBAR = $30;
  ROLE_SYSTEM_PAGETABLIST = $3C;

  STATE_SYSTEM_UNAVAILABLE = $1;
  STATE_SYSTEM_SELECTED = $2;
  STATE_SYSTEM_FOCUSED = $4;
  STATE_SYSTEM_PRESSED = $8;
  STATE_SYSTEM_READONLY = $40;
  STATE_SYSTEM_DEFAULT = $100;
  STATE_SYSTEM_EXPANDED = $200;
  STATE_SYSTEM_COLLAPSED = $400;
  STATE_SYSTEM_INVISIBLE = $8000;
  STATE_SYSTEM_FOCUSABLE = $100000;
  STATE_SYSTEM_SELECTABLE = $200000;
  STATE_SYSTEM_HASPOPUP = $40000000;

  // names of default actions
  ACC_PRESS = 'Press';
  ACC_SELECT = 'Select';
  ACC_OPEN = 'Open';

  EVENT_OBJECT_REORDER = $8004;
  EVENT_OBJECT_FOCUS = $8005;
  EVENT_OBJECT_SELECTION = $8006;
  EVENT_OBJECT_STATECHANGE = $800A;
  EVENT_OBJECT_NAMECHANGE = $800C;
  EVENT_OBJECT_VALUECHANGE = $800E;

type
  { the parameters are raw pointers: the callers are not pascal, what they
    pass for a result is not initialized }
  IAccessible = interface(IDispatch)
    ['{618736E0-3C3D-11CF-810C-00AA00389B71}']
    function get_accParent(ppdispParent: PPointer): HRESULT; stdcall;
    function get_accChildCount(pcountChildren: PLongInt): HRESULT; stdcall;
    function get_accChild(varChild: TVarData; ppdispChild: PPointer): HRESULT; stdcall;
    function get_accName(varChild: TVarData; pszName: PPointer): HRESULT; stdcall;
    function get_accValue(varChild: TVarData; pszValue: PPointer): HRESULT; stdcall;
    function get_accDescription(varChild: TVarData; pszDescription: PPointer): HRESULT; stdcall;
    function get_accRole(varChild: TVarData; pvarRole: PVarData): HRESULT; stdcall;
    function get_accState(varChild: TVarData; pvarState: PVarData): HRESULT; stdcall;
    function get_accHelp(varChild: TVarData; pszHelp: PPointer): HRESULT; stdcall;
    function get_accHelpTopic(pszHelpFile: PPointer; varChild: TVarData; pidTopic: PLongInt): HRESULT; stdcall;
    function get_accKeyboardShortcut(varChild: TVarData; pszShortcut: PPointer): HRESULT; stdcall;
    function get_accFocus(pvarChild: PVarData): HRESULT; stdcall;
    function get_accSelection(pvarChildren: PVarData): HRESULT; stdcall;
    function get_accDefaultAction(varChild: TVarData; pszAction: PPointer): HRESULT; stdcall;
    function accSelect(flagsSelect: LongInt; varChild: TVarData): HRESULT; stdcall;
    function accLocation(pxLeft, pyTop, pcxWidth, pcyHeight: PLongInt; varChild: TVarData): HRESULT; stdcall;
    function accNavigate(navDir: LongInt; varStart: TVarData; pvarEndUpAt: PVarData): HRESULT; stdcall;
    function accHitTest(xLeft, yTop: LongInt; pvarChild: PVarData): HRESULT; stdcall;
    function accDoDefaultAction(varChild: TVarData): HRESULT; stdcall;
    function put_accName(varChild: TVarData; szName: Pointer): HRESULT; stdcall;
    function put_accValue(varChild: TVarData; szValue: Pointer): HRESULT; stdcall;
  end;

  { a control or a part of it }
  TTHAccInfo = record
    Role: Integer;
    State: Cardinal;     // more bits than windows knows
    Name: UnicodeString; // '' for a control: the text windows has for it
    Value: UnicodeString;
    Description: UnicodeString;
    Action: UnicodeString; // the name of the default action, '' for none
    Bounds: TRect;       // of a part, in client coordinates
  end;

  { Part: 0 the control itself, from 1 on its parts }
  TTHAccDescribeEvent = procedure(Part: Integer; var Info: TTHAccInfo) of object;
  TTHAccPressEvent = procedure(Part: Integer) of object;
  TTHAccCountEvent = function: Integer of object;

  { lives as long as the window of the control (MakeAccessible); a screen
    reader may keep it longer, it answers with an error then }
  TTHAccessible = class(TInterfacedObject, IDispatch, IAccessible)
  private
    FControl: TWinControl;
    FStd: IAccessible;
    FDescribe: TTHAccDescribeEvent;
    FPress: TTHAccPressEvent;
    FCount: TTHAccCountEvent;
    function Parts: Integer;
    function ChildWindow(Index: Integer): HWND;
    function ChildWindows: Integer;
    function Info(Part: Integer): TTHAccInfo;
    { the control (Part 0), a part or, numbered after the parts, a child window
      (Part -1). Obj is the object of windows for the window, the child window
      or else the control }
    function Ready(const varChild: TVarData; out Part: Integer; out Obj: IAccessible;
      out Res: HRESULT): Boolean;
    function PartWith(Bits: Cardinal): Integer;
    procedure Detach;
    // the result of WM_GETOBJECT for OBJID_CLIENT
    function Answer(WParam: WPARAM): LRESULT;
  public
    constructor Create(AControl: TWinControl; ADescribe: TTHAccDescribeEvent;
      APress: TTHAccPressEvent; ACount: TTHAccCountEvent);
    { IDispatch }
    function GetTypeInfoCount(out Count: LongInt): HRESULT; stdcall;
    function GetTypeInfo(Index, LocaleID: LongInt; out TypeInfo): HRESULT; stdcall;
    function GetIDsOfNames(const IID: TGUID; Names: Pointer; NameCount, LocaleID: LongInt; DispIDs: Pointer): HRESULT; stdcall;
    function Invoke(DispID: LongInt; const IID: TGUID; LocaleID: LongInt; Flags: Word; var Params; VarResult, ExcepInfo, ArgErr: Pointer): HRESULT; stdcall;
    { IAccessible }
    function get_accParent(ppdispParent: PPointer): HRESULT; stdcall;
    function get_accChildCount(pcountChildren: PLongInt): HRESULT; stdcall;
    function get_accChild(varChild: TVarData; ppdispChild: PPointer): HRESULT; stdcall;
    function get_accName(varChild: TVarData; pszName: PPointer): HRESULT; stdcall;
    function get_accValue(varChild: TVarData; pszValue: PPointer): HRESULT; stdcall;
    function get_accDescription(varChild: TVarData; pszDescription: PPointer): HRESULT; stdcall;
    function get_accRole(varChild: TVarData; pvarRole: PVarData): HRESULT; stdcall;
    function get_accState(varChild: TVarData; pvarState: PVarData): HRESULT; stdcall;
    function get_accHelp(varChild: TVarData; pszHelp: PPointer): HRESULT; stdcall;
    function get_accHelpTopic(pszHelpFile: PPointer; varChild: TVarData; pidTopic: PLongInt): HRESULT; stdcall;
    function get_accKeyboardShortcut(varChild: TVarData; pszShortcut: PPointer): HRESULT; stdcall;
    function get_accFocus(pvarChild: PVarData): HRESULT; stdcall;
    function get_accSelection(pvarChildren: PVarData): HRESULT; stdcall;
    function get_accDefaultAction(varChild: TVarData; pszAction: PPointer): HRESULT; stdcall;
    function accSelect(flagsSelect: LongInt; varChild: TVarData): HRESULT; stdcall;
    function accLocation(pxLeft, pyTop, pcxWidth, pcyHeight: PLongInt; varChild: TVarData): HRESULT; stdcall;
    function accNavigate(navDir: LongInt; varStart: TVarData; pvarEndUpAt: PVarData): HRESULT; stdcall;
    function accHitTest(xLeft, yTop: LongInt; pvarChild: PVarData): HRESULT; stdcall;
    function accDoDefaultAction(varChild: TVarData): HRESULT; stdcall;
    function put_accName(varChild: TVarData; szName: Pointer): HRESULT; stdcall;
    function put_accValue(varChild: TVarData; szValue: Pointer): HRESULT; stdcall;
  end;

{ to be called in CreateWnd of a self drawn control, after inherited.
  ADescribe: what it and its parts are
  APress: does the default action, nil without one
  ACount: how many parts it has, nil without parts }
procedure MakeAccessible(AControl: TWinControl; ADescribe: TTHAccDescribeEvent;
  APress: TTHAccPressEvent = nil; ACount: TTHAccCountEvent = nil);

{ tells screen readers that something changed (EVENT_OBJECT_xx) }
procedure AccChanged(AControl: TWinControl; AEvent: DWORD; APart: Integer = 0);

var
  { set by the program: a script or an ai tool runs, and the window that Wnd
    is in takes no input until it ends. asked where input does not come as a
    message of mouse or keyboard }
  InputLocked: function(Wnd: HWND): Boolean = nil;
  // a locked window was to be closed: do it after the run
  CloseLater: procedure(Wnd: HWND) = nil;

implementation

uses
  CommCtrl, THCallbacks;

const
  NOT_CONNECTED = HRESULT($800401FD); // CO_E_OBJNOTCONNECTED
  OBJID_CLIENT_ID = LongInt($FFFFFFFC);
  OBJID_WINDOW_ID = 0;
  SELF_ID: TVarData = (vtype: varInteger; vinteger: 0); // CHILDID_SELF
  SELFLAG_TAKESELECTION = 2;
  NAVDIR_NEXT = 5;
  NAVDIR_PREVIOUS = 6;
  NAVDIR_FIRSTCHILD = 7;
  NAVDIR_LASTCHILD = 8;

function CreateStdAccessibleObject(Wnd: HWND; idObject: LongInt; const riid: TGUID;
  out ppvObject): HRESULT; stdcall; external 'oleacc.dll';
function AccessibleObjectFromWindow(Wnd: HWND; dwId: LongInt; const riid: TGUID;
  out ppvObject): HRESULT; stdcall; external 'oleacc.dll';
function LresultFromObject(const riid: TGUID; wParam: WPARAM; pAcc: Pointer): LRESULT;
  stdcall; external 'oleacc.dll';
function CoDisconnectObject(pUnk: Pointer; dwReserved: DWORD): HRESULT; stdcall;
  external 'ole32.dll';
procedure NotifyWinEvent(event: DWORD; hwnd: HWND; idObject, idChild: LongInt);
  stdcall; external 'user32.dll';
function SysAllocString(psz: PWideChar): Pointer; stdcall; external 'oleaut32.dll';

// TVarData goes by value where windows has a VARIANT
{$IF SizeOf(TVarData) <> 8 + 2 * SizeOf(Pointer)}
  {$ERROR TVarData is not as large as a VARIANT}
{$ENDIF}

{ whether the control takes a click, asked when the click comes: not while it
  is disabled or hidden, behind an open dialog (its form is disabled then) or
  locked by a run }
function TakesClick(Wnd: HWND): Boolean;
begin
  Result := IsWindowEnabled(Wnd) and IsWindowEnabled(GetAncestor(Wnd, GA_ROOT)) and
    IsWindowVisible(Wnd) and not (Assigned(InputLocked) and InputLocked(Wnd));
end;

procedure SetText(P: PPointer; const S: UnicodeString; var Res: HRESULT);
begin
  if S = '' then
  begin
    P^ := nil;
    Res := S_FALSE;
  end
  else
    P^ := SysAllocString(PWideChar(S));
end;

procedure SetLong(P: PVarData; Value: LongInt);
begin
  FillChar(P^, SizeOf(P^), 0);
  P^.vtype := varInteger;
  P^.vinteger := Value;
end;

{ TTHAccessible }

constructor TTHAccessible.Create(AControl: TWinControl; ADescribe: TTHAccDescribeEvent;
  APress: TTHAccPressEvent; ACount: TTHAccCountEvent);
begin
  inherited Create;
  FControl := AControl;
  FDescribe := ADescribe;
  FPress := APress;
  FCount := ACount;
  // the reference of the window
  _AddRef;
end;

procedure TTHAccessible.Detach;
begin
  FControl := nil;
  FDescribe := nil;
  FPress := nil;
  FCount := nil;
  if FStd <> nil then
  begin
    // nobody outside may use it any more
    CoDisconnectObject(Pointer(IAccessible(Self)), 0);
    FStd := nil;
  end;
  // the reference of the window; may free the object, nothing may follow
  _Release;
end;

function TTHAccessible.Answer(WParam: WPARAM): LRESULT;
begin
  Result := 0;
  if (FStd = nil) and (CreateStdAccessibleObject(FControl.Handle, OBJID_CLIENT_ID,
    IAccessible, FStd) <> S_OK) then
    Exit;
  Result := LresultFromObject(IAccessible, WParam, Pointer(IAccessible(Self)));
end;

function TTHAccessible.Parts: Integer;
begin
  Result := 0;
  if Assigned(FCount) then
  try
    Result := FCount();
  except
    CallbackFailed;
  end;
end;

function TTHAccessible.ChildWindow(Index: Integer): HWND;
begin
  Result := GetWindow(FControl.Handle, GW_CHILD);
  while (Result <> 0) and (Index > 1) do
  begin
    Result := GetWindow(Result, GW_HWNDNEXT);
    Dec(Index);
  end;
end;

function TTHAccessible.ChildWindows: Integer;
var
  W: HWND;
begin
  Result := 0;
  W := ChildWindow(1);
  while W <> 0 do
  begin
    Inc(Result);
    W := GetWindow(W, GW_HWNDNEXT);
  end;
end;

// called from outside (oleacc): an exception of the control must not go there
function TTHAccessible.Info(Part: Integer): TTHAccInfo;
begin
  Result := Default(TTHAccInfo);
  try
    FDescribe(Part, Result);
  except
    CallbackFailed;
    Result := Default(TTHAccInfo);
  end;
end;

function TTHAccessible.Ready(const varChild: TVarData; out Part: Integer;
  out Obj: IAccessible; out Res: HRESULT): Boolean;
var
  N: Integer;
  W: HWND;
begin
  Part := -1;
  Obj := FStd;
  Res := S_OK;
  if (FControl = nil) or (FStd = nil) then
    Res := NOT_CONNECTED
  else if (varChild.vtype <> varInteger) or (varChild.vinteger < 0) then
    Res := E_INVALIDARG
  else
  begin
    N := Parts;
    if varChild.vinteger <= N then
      Part := varChild.vinteger
    else
    begin
      W := ChildWindow(varChild.vinteger - N);
      if W = 0 then
        Res := E_INVALIDARG
      else
        Res := AccessibleObjectFromWindow(W, OBJID_WINDOW_ID, IAccessible, Obj);
    end;
  end;
  Result := Res = S_OK;
end;

// the first part with one of these state bits, 0 for none
function TTHAccessible.PartWith(Bits: Cardinal): Integer;
var
  i: Integer;
begin
  for i := 1 to Parts do
    if Info(i).State and Bits <> 0 then
      Exit(i);
  Result := 0;
end;

function TTHAccessible.GetTypeInfoCount(out Count: LongInt): HRESULT; stdcall;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  Result := FStd.GetTypeInfoCount(Count);
end;

function TTHAccessible.GetTypeInfo(Index, LocaleID: LongInt; out TypeInfo): HRESULT; stdcall;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  Result := FStd.GetTypeInfo(Index, LocaleID, TypeInfo);
end;

function TTHAccessible.GetIDsOfNames(const IID: TGUID; Names: Pointer; NameCount, LocaleID: LongInt; DispIDs: Pointer): HRESULT; stdcall;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  Result := FStd.GetIDsOfNames(IID, Names, NameCount, LocaleID, DispIDs);
end;

function TTHAccessible.Invoke(DispID: LongInt; const IID: TGUID; LocaleID: LongInt; Flags: Word; var Params; VarResult, ExcepInfo, ArgErr: Pointer): HRESULT; stdcall;
begin
  // screen readers use IAccessible itself; the standard object would answer
  // with its own role here
  Result := E_NOTIMPL;
end;

function TTHAccessible.get_accParent(ppdispParent: PPointer): HRESULT; stdcall;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  Result := FStd.get_accParent(ppdispParent);
end;

function TTHAccessible.get_accChildCount(pcountChildren: PLongInt): HRESULT; stdcall;
begin
  pcountChildren^ := 0;
  if FStd = nil then Exit(NOT_CONNECTED);
  pcountChildren^ := Parts + ChildWindows;
  Result := S_OK;
end;

function TTHAccessible.get_accChild(varChild: TVarData; ppdispChild: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  ppdispChild^ := nil;
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  // a part has no object of its own
  if Part >= 0 then
    Result := S_FALSE
  else
    Result := Obj.QueryInterface(IDispatch, ppdispChild^);
end;

function TTHAccessible.get_accName(varChild: TVarData; pszName: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
  S: UnicodeString;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part < 0 then
    Exit(Obj.get_accName(SELF_ID, pszName));
  S := Info(Part).Name;
  if (S = '') and (Part = 0) then
    Result := Obj.get_accName(SELF_ID, pszName)
  else
    SetText(pszName, S, Result);
end;

function TTHAccessible.get_accValue(varChild: TVarData; pszValue: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
  S: UnicodeString;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part < 0 then
    Exit(Obj.get_accValue(SELF_ID, pszValue));
  S := Info(Part).Value;
  if (S = '') and (Part = 0) then
    Result := Obj.get_accValue(SELF_ID, pszValue)
  else
    SetText(pszValue, S, Result);
end;

function TTHAccessible.get_accDescription(varChild: TVarData; pszDescription: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
  S: UnicodeString;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part < 0 then
    Exit(Obj.get_accDescription(SELF_ID, pszDescription));
  S := Info(Part).Description;
  if (S = '') and (Part = 0) then
    Result := Obj.get_accDescription(SELF_ID, pszDescription)
  else
    SetText(pszDescription, S, Result);
end;

function TTHAccessible.get_accRole(varChild: TVarData; pvarRole: PVarData): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part < 0 then
    Result := Obj.get_accRole(SELF_ID, pvarRole)
  else
    SetLong(pvarRole, Info(Part).Role);
end;

function TTHAccessible.get_accState(varChild: TVarData; pvarState: PVarData): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
  R: TRect;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part > 0 then
  begin
    // disabled and hidden with its control
    FillChar(pvarState^, SizeOf(pvarState^), 0);
    if (Obj.get_accState(SELF_ID, pvarState) <> S_OK) or (pvarState^.vtype <> varInteger) then
      SetLong(pvarState, 0);
    pvarState^.vinteger := (pvarState^.vinteger and
      (STATE_SYSTEM_UNAVAILABLE or STATE_SYSTEM_INVISIBLE)) or LongInt(Info(Part).State);
    if not IntersectRect(R, Info(Part).Bounds, FControl.ClientRect) then
      pvarState^.vinteger := pvarState^.vinteger or STATE_SYSTEM_INVISIBLE;
    Exit;
  end;
  FillChar(pvarState^, SizeOf(pvarState^), 0);
  Result := Obj.get_accState(SELF_ID, pvarState);
  if (Part = 0) and (Result = S_OK) and (pvarState^.vtype = varInteger) then
    pvarState^.vinteger := pvarState^.vinteger or LongInt(Info(0).State);
end;

function TTHAccessible.get_accHelp(varChild: TVarData; pszHelp: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part <= 0 then
    Result := Obj.get_accHelp(SELF_ID, pszHelp)
  else
    SetText(pszHelp, '', Result);
end;

function TTHAccessible.get_accHelpTopic(pszHelpFile: PPointer; varChild: TVarData; pidTopic: PLongInt): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part <= 0 then
    Result := Obj.get_accHelpTopic(pszHelpFile, SELF_ID, pidTopic)
  else
    Result := DISP_E_MEMBERNOTFOUND;
end;

function TTHAccessible.get_accKeyboardShortcut(varChild: TVarData; pszShortcut: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part <= 0 then
    Result := Obj.get_accKeyboardShortcut(SELF_ID, pszShortcut)
  else
    SetText(pszShortcut, '', Result);
end;

function TTHAccessible.get_accFocus(pvarChild: PVarData): HRESULT; stdcall;
var
  i: Integer;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  FillChar(pvarChild^, SizeOf(pvarChild^), 0);
  Result := FStd.get_accFocus(pvarChild);
  if (Result = S_OK) and (pvarChild^.vtype = varInteger) and (pvarChild^.vinteger = 0) then
  begin
    i := PartWith(STATE_SYSTEM_FOCUSED);
    if i > 0 then
      SetLong(pvarChild, i);
  end;
end;

function TTHAccessible.get_accSelection(pvarChildren: PVarData): HRESULT; stdcall;
var
  i: Integer;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  i := PartWith(STATE_SYSTEM_SELECTED);
  if i > 0 then
  begin
    SetLong(pvarChildren, i);
    Exit(S_OK);
  end;
  FillChar(pvarChildren^, SizeOf(pvarChildren^), 0);
  Result := FStd.get_accSelection(pvarChildren);
end;

function TTHAccessible.get_accDefaultAction(varChild: TVarData; pszAction: PPointer): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part < 0 then
    Exit(Obj.get_accDefaultAction(SELF_ID, pszAction));
  SetText(pszAction, Info(Part).Action, Result);
end;

function TTHAccessible.accSelect(flagsSelect: LongInt; varChild: TVarData): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part <= 0 then
    Result := Obj.accSelect(flagsSelect, SELF_ID)
  else if (flagsSelect and SELFLAG_TAKESELECTION <> 0) and
    (Info(Part).State and STATE_SYSTEM_SELECTABLE <> 0) then
    Result := accDoDefaultAction(varChild)
  else
    Result := DISP_E_MEMBERNOTFOUND;
end;

function TTHAccessible.accLocation(pxLeft, pyTop, pcxWidth, pcyHeight: PLongInt; varChild: TVarData): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
  R: TRect;
  P: TPoint;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part <= 0 then
    Exit(Obj.accLocation(pxLeft, pyTop, pcxWidth, pcyHeight, SELF_ID));
  R := Info(Part).Bounds;
  P := R.TopLeft;
  Windows.ClientToScreen(FControl.Handle, P);
  pxLeft^ := P.X;
  pyTop^ := P.Y;
  pcxWidth^ := R.Right - R.Left;
  pcyHeight^ := R.Bottom - R.Top;
end;

function TTHAccessible.accNavigate(navDir: LongInt; varStart: TVarData; pvarEndUpAt: PVarData): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
  N: Integer;
begin
  if not Ready(varStart, Part, Obj, Result) then
    Exit;
  FillChar(pvarEndUpAt^, SizeOf(pvarEndUpAt^), 0);
  N := Parts;
  if (N = 0) or (Part < 0) then
    Exit(Obj.accNavigate(navDir, SELF_ID, pvarEndUpAt));
  if Part = 0 then
    case navDir of
      NAVDIR_FIRSTCHILD: Part := 1;
      NAVDIR_LASTCHILD: Part := N;
    else
      Exit(Obj.accNavigate(navDir, SELF_ID, pvarEndUpAt));
    end
  else
    case navDir of
      NAVDIR_NEXT: Inc(Part);
      NAVDIR_PREVIOUS: Dec(Part);
    else
      Part := 0;
    end;
  if (Part < 1) or (Part > N) then
    Result := S_FALSE
  else
    SetLong(pvarEndUpAt, Part);
end;

function TTHAccessible.accHitTest(xLeft, yTop: LongInt; pvarChild: PVarData): HRESULT; stdcall;
var
  P: TPoint;
  i: Integer;
begin
  if FStd = nil then Exit(NOT_CONNECTED);
  P := Point(xLeft, yTop);
  Windows.ScreenToClient(FControl.Handle, P);
  for i := 1 to Parts do
    if PtInRect(Info(i).Bounds, P) then
    begin
      SetLong(pvarChild, i);
      Exit(S_OK);
    end;
  FillChar(pvarChild^, SizeOf(pvarChild^), 0);
  Result := FStd.accHitTest(xLeft, yTop, pvarChild);
end;

function TTHAccessible.accDoDefaultAction(varChild: TVarData): HRESULT; stdcall;
var
  Part: Integer;
  Obj: IAccessible;
begin
  if not Ready(varChild, Part, Obj, Result) then
    Exit;
  if Part < 0 then
    Exit(Obj.accDoDefaultAction(SELF_ID));
  if not Assigned(FPress) or (Info(Part).Action = '') or not FControl.HandleAllocated or
    not TakesClick(FControl.Handle) then
    Exit(DISP_E_MEMBERNOTFOUND);
  // later: the click may open a dialog, the caller must not wait for its end
  if not PostMessage(FControl.Handle, BM_CLICK, Part, 0) then
    Result := E_FAIL;
end;

function TTHAccessible.put_accName(varChild: TVarData; szName: Pointer): HRESULT; stdcall;
begin
  Result := E_NOTIMPL;
end;

function TTHAccessible.put_accValue(varChild: TVarData; szValue: Pointer): HRESULT; stdcall;
begin
  Result := E_NOTIMPL;
end;

const
  ACC_SUBCLASS_ID = $4D41; // 'MA'

{ the lcl passes only messages from WM_USER on to a control: WM_GETOBJECT and
  BM_CLICK have to be caught at the window }
function AccProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  Id: UINT_PTR; Ref: DWORD_PTR): LRESULT; stdcall;
var
  Acc: TTHAccessible;
begin
  try
    Acc := TTHAccessible(Ref);
    case Msg of
      WM_GETOBJECT:
        // 32 bits, sent with or without the sign; the other objects of the
        // window (frame, caret) are for windows
        if LongInt(LP and $FFFFFFFF) = OBJID_CLIENT_ID then
        begin
          Result := Acc.Answer(WP);
          if Result <> 0 then
            Exit;
        end;
      BM_CLICK:
        begin
          // WP: the part; the ones there may be fewer by now
          if Assigned(Acc.FPress) and TakesClick(Wnd) and (WP <= WPARAM(Acc.Parts)) and
            (Acc.Info(WP).Action <> '') then
            Acc.FPress(WP);
          Exit(0);
        end;
      WM_NCDESTROY:
        begin
          RemoveWindowSubclass(Wnd, @AccProc, Id);
          Acc.Detach;
        end;
    end;
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure MakeAccessible(AControl: TWinControl; ADescribe: TTHAccDescribeEvent;
  APress: TTHAccPressEvent; ACount: TTHAccCountEvent);
var
  Acc: TTHAccessible;
begin
  Acc := TTHAccessible.Create(AControl, ADescribe, APress, ACount);
  if not SetWindowSubclass(AControl.Handle, @AccProc, ACC_SUBCLASS_ID, DWORD_PTR(Acc)) then
    Acc.Detach;
end;

procedure AccChanged(AControl: TWinControl; AEvent: DWORD; APart: Integer);
begin
  if AControl.HandleAllocated then
    NotifyWinEvent(AEvent, AControl.Handle, OBJID_CLIENT_ID, APart);
end;

end.
