(*
  Tiny Hexer - module: forms of scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the script functions GUICREATE ... for dialogs a script builds itself. a
  form belongs to no script: it stays until GUIDESTROY or the end of the
  program, its events then do nothing any more. the form "window" of a script
  with OPTION WINDOW is the inside of its tool window (uScriptWindow).
*)
unit uScriptForms;

{$mode delphi}

interface

uses
  Classes, Controls, uModules, uPlugins, uScriptControls;

type
  TScriptForms = class(TModule)
  private
    FRoots: TFPList;                 // elements without a parent, mostly forms
    FFuncs: array of TObject;        // one per entry of the table
    FCaller: TCustomPlugin;          // of the function that runs
    function FindRoot(const AName: string): TControl;
    { the element with the path root[.parent].name, nil without. its parts;
      an exception without root or parent }
    function Find(const Path: string; out Root, Parent: TControl; out Name: string): TControl;
    // an exception without
    function Need(const Path: string): TControl;
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

implementation

uses
  SysUtils, StrUtils, SysConst, TypInfo, Forms, StdCtrls, ExtCtrls, THThemeCore, uCmdEffect, uExpression,
  uScript, uScriptCheck, uScriptEvents, uScriptWindow, uStrings, uUtils;

const
  PROP_NAMES: array[0..42] of string = (
    'ALIGN', 'ALLOWGRAYED', 'AUTOSELECT', 'AUTOSIZE', 'BORDERICONS', 'BORDERSTYLE',
    'CANCEL', 'CAPTION', 'CHECKED', 'CLIENTHEIGHT', 'CLIENTWIDTH', 'COLOR', 'COLUMNS',
    'DEFAULT', 'ENABLED', 'FONT.COLOR', 'FONT.HEIGHT', 'FONT.NAME', 'FONT.STYLE',
    'HEIGHT', 'HIDESELECTION', 'KEY', 'LAYOUT', 'LEFT', 'MAXLENGTH', 'MULTISELECT',
    'PARENTCOLOR', 'PARENTFONT', 'PASSWORDCHAR', 'POSITION', 'READONLY', 'SCROLLBARS',
    'SHIFT', 'STATE', 'STYLE', 'TAG', 'TEXT', 'TOP', 'TRANSPARENT', 'VISIBLE',
    'WIDTH', 'WINDOWSTATE', 'WORDWRAP');

  OWN_PROP_NAMES: array[0..7] of string = (
    'FOCUSED', 'ITEMINDEX', 'ITEMS', 'MODALRESULT', 'SELCOUNT', 'SELLENGTH',
    'SELSTART', 'SELTEXT');

  EVENT_NAMES: array[0..11] of string = (
    'ONCHANGE', 'ONCLICK', 'ONCLOSE', 'ONCREATE', 'ONDBLCLICK', 'ONDESTROY',
    'ONENTER', 'ONEXIT', 'ONHIDE', 'ONKEY', 'ONSELECT', 'ONSHOW');

  // cannot be set for the tool window of a script
  WINDOW_FIXED: array[0..19] of string = ('ALIGN', 'AUTOSIZE', 'BORDERICONS', 'BORDERSTYLE',
    'CLIENTHEIGHT', 'CLIENTWIDTH', 'ENABLED', 'HEIGHT', 'LEFT', 'MODALRESULT', 'ONCLOSE', 'ONCREATE',
    'ONDESTROY', 'ONHIDE', 'ONSHOW', 'POSITION', 'TOP', 'VISIBLE', 'WIDTH', 'WINDOWSTATE');

resourcestring
  STR_GUI_CONTROL_EXISTS = 'A GUI element named "%s" already exists';
  STR_GUI_ROOT_MISSING = 'No GUI root element named "%s" found';
  STR_GUI_PARENT_MISSING = 'No GUI parent element named "%s" found';
  STR_GUI_CONTROL_MISSING = 'No GUI element named "%s" found';
  STR_GUI_NONAME = 'GUI elements must have a name';
  STR_GUI_UNKNOWN_CLASS = 'Unknown GUI element class "%s"';
  STR_GUI_UNKNOWN_PROP = 'No property "%s" for GUI element "%s" available';
  STR_GUI_NO_ITEMS = 'GUI element "%s" has no items';
  STR_GUI_ITEM_INDEX = 'Index %d is out of range for GUI element "%s"';
  STR_GUI_TOOL_WINDOW = 'Not possible with the tool window of a script: %s';
  STR_GUI_EVENT = 'Cannot set handler "%s"';

type
  TGuiProc = procedure(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
    var Res: TPluginVar);

  TGuiEntry = record
    Name: string;
    MinP, MaxP: Integer;
    Kind: TPluginVarKind;
    Proc: TGuiProc;
  end;

  // a function for a script: errors become errors of the script
  TGuiFunc = class
    Module: TScriptForms;
    Entry: TGuiEntry;
    procedure Get(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
  end;

  // calls a label of a script for an event
  TLabelCall = class
    Script: TScript;
    Number: Cardinal;
    LabelName: string;
    procedure Call(Sender: TObject; AShift: Word);
    procedure Fire(Sender: TObject);
    procedure FireDouble(Sender: TObject);
  end;

const
  GUI_SHIFT_MDBL = 64;

{ TLabelCall }

{ an error in an event routine is always a message and the script goes on.
  the routine may free the form and with it this object }
procedure TLabelCall.Call(Sender: TObject; AShift: Word);
begin
  try
    // the script may be gone, or another one is at its address
    if IsLiveScript(Script) and (Script.Number = Number) then
    begin
      if IsPublishedProp(Sender, 'Shift') then
        SetOrdProp(Sender, 'Shift', AShift);
      Script.InjectCall(LabelName);
    end;
  except
    on EAbort do;
    on E: Exception do
      if Assigned(Application.OnException) then
        Application.OnException(Sender, E);
  end;
  Application.ProcessMessages;
end;

procedure TLabelCall.Fire(Sender: TObject);
begin
  Call(Sender, EventShift);
end;

// ONDBLCLICK
procedure TLabelCall.FireDouble(Sender: TObject);
begin
  Call(Sender, EventShift or GUI_SHIFT_MDBL);
end;

function FormOf(C: TObject): TScriptForm;
begin
  Result := nil;
  while (C is TControl) and not (C is TScriptForm) do
    C := TControl(C).Owner;
  if C is TScriptForm then
    Result := TScriptForm(C);
end;

function LabelCall(Form: TScriptForm; Script: TScript; const LabelName: string): TLabelCall;
var
  i: Integer;
begin
  for i := 0 to Form.Handlers.Count - 1 do
  begin
    Result := TLabelCall(Form.Handlers[i]);
    if (Result.Script = Script) and (Result.Number = Script.Number) and
      SameText(Result.LabelName, LabelName) then
      Exit;
  end;
  Result := TLabelCall.Create;
  Result.Script := Script;
  Result.Number := Script.Number;
  Result.LabelName := LabelName;
  Form.Handlers.Add(Result);
end;

{ arguments and results }

function IsText(const V: TPluginVar): Boolean;
begin
  Result := V.Kind in [vkText, vkChar];
end;

// a character is a text here
function NumArg(Script: TCustomPlugin; const V: TPluginVar): Int64;
begin
  Result := 0;
  if V.Kind = vkFile then
    Result := V.F_Value
  else if (V.Kind <> vkChar) and Script.IsOrdinalVar(V) then
    Result := Script.OrdinalVarValue(V)
  else
    Script.TypeMismatchError;
end;

function TextArg(Script: TCustomPlugin; const V: TPluginVar): string;
begin
  Result := '';
  if IsText(V) then
    Result := Script.TextVarValue(V)
  else
    Script.TypeMismatchError;
end;

procedure SetInt(var Res: TPluginVar; const Value: Int64);
begin
  Res.Kind := vkSigQWord;
  Res.SQ_Value := Value;
end;

procedure SetText(var Res: TPluginVar; const Value: string);
begin
  Res.Kind := vkText;
  Res.T_Value := Value;
end;

procedure SetHandle(var Res: TPluginVar; C: TControl);
begin
  if C is TWinControl then
    SetInt(Res, TWinControl(C).Handle)
  else
    SetInt(Res, 1);
end;

{ TGuiFunc }

procedure TGuiFunc.Get(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
var
  Before: TCustomPlugin;
begin
  Before := Module.FCaller;
  Module.FCaller := Sender;
  Res._Tag.HasTag := False;
  Res.T_Value := '';
  try
    try
      Entry.Proc(Module, Sender, Args, Res);
    except
      on EPlugin do
        raise;
      on E: Exception do
        if E.Message = '' then
          Sender.Error(STR_ERR_UNKNOWN, PLUGIN_ERROR_UNKNOWN)
        else
          Sender.Error(E.Message, PLUGIN_ERROR_UNKNOWN);
    end;
  finally
    Module.FCaller := Before;
  end;
end;

// the user places, opens and closes the tool window, not the script
function IsToolWindow(C: TControl): Boolean;
begin
  Result := (C is TScriptForm) and (C.Owner is TScriptWindow);
end;

procedure NoToolWindow(C: TControl; const What: string);
begin
  if IsToolWindow(C) then
    raise Exception.CreateFmt(STR_GUI_TOOL_WINDOW, [What]);
end;

{ properties }

procedure UnknownProp(const PropName: string; C: TControl);
begin
  raise Exception.CreateFmt(STR_GUI_UNKNOWN_PROP, [PropName, C.Name]);
end;

function PropNameOf(const S: string; C: TControl): string;
begin
  Result := AnsiUpperCase(S);
  if StartsStr('FONT', Result) and not StartsStr('FONT.', Result) and (Result <> 'FONT') then
    Insert('.', Result, 5);
  if (AnsiIndexText(Result, PROP_NAMES) < 0) and (AnsiIndexText(Result, OWN_PROP_NAMES) < 0) and
    (AnsiIndexText(Result, EVENT_NAMES) < 0) then
    UnknownProp(Result, C);
end;

function ItemsOf(C: TControl): TStrings;
begin
  if C is TComboBox then
    Result := TComboBox(C).Items
  else if C is TListBox then
    Result := TListBox(C).Items
  else if C is TMemo then
    Result := TMemo(C).Lines
  else if C is TScriptRadioGroup then
    Result := TScriptRadioGroup(C).Items
  else
    Result := nil;
end;

{ the published property PropName (also FONT.NAME) of Ref or of an object in
  it: the object that has it, nil without }
function FindProp(Ref: TObject; const PropName, Prefix: string; out Info: PPropInfo): TObject;
var
  Props: PPropList;
  i, N: Integer;
begin
  Result := nil;
  Info := nil;
  if Ref = nil then
    Exit;
  N := GetPropList(Ref, Props);
  if N > 0 then
  try
    for i := 0 to N - 1 do
    begin
      if Props^[i]^.PropType^.Kind = tkClass then
        Result := FindProp(GetObjectProp(Ref, Props^[i]), PropName, Prefix + Props^[i]^.Name + '.', Info)
      else if SameText(PropName, Prefix + Props^[i]^.Name) then
      begin
        Result := Ref;
        Info := Props^[i];
      end;
      if Result <> nil then
        Exit;
    end;
  finally
    FreeMem(Props);
  end;
end;

// only what the vcl class publishes
function NeedPublished(C: TControl; const PropName: string; out Info: PPropInfo): TObject;
begin
  Result := nil;
  if VclHasProp(C, PropName) then
    Result := FindProp(C, PropName, '', Info);
  if Result = nil then
    UnknownProp(PropName, C);
end;

procedure SetPublished(Script: TCustomPlugin; C: TControl; const PropName: string;
  const Value: TPluginVar);
var
  Ref: TObject;
  Info: PPropInfo;
  Data: PTypeData;

  function Ranged(const AMin, AMax: Int64): Int64;
  begin
    Result := NumArg(Script, Value);
    if (Result < AMin) or (Result > AMax) then
      raise ERangeError.Create(SRangeError);
  end;

  // the name of a label; '' or 0: none
  procedure SetEvent;
  var
    M: TMethod;
    Form: TScriptForm;
    LabelName: string;
  begin
    M := Default(TMethod);
    LabelName := '';
    if IsText(Value) then
      LabelName := Script.TextVarValue(Value)
    else if NumArg(Script, Value) <> 0 then
      raise Exception.CreateFmt(STR_GUI_EVENT, [PropName]);
    if LabelName <> '' then
    begin
      Form := FormOf(Ref);
      if Form = nil then
        raise Exception.CreateFmt(STR_GUI_EVENT, [PropName]);
      if SameText(PropName, 'ONDBLCLICK') then
        M.Code := @TLabelCall.FireDouble
      else
        M.Code := @TLabelCall.Fire;
      M.Data := LabelCall(Form, Script as TScript, LabelName);
    end;
    SetMethodProp(Ref, Info, M);
  end;

begin
  Ref := NeedPublished(C, PropName, Info);
  Data := GetTypeData(Info^.PropType);
  case Info^.PropType^.Kind of
    tkEnumeration, tkBool:
      if IsText(Value) then
        SetVclEnumProp(Ref, Info, Script.TextVarValue(Value))
      else
        SetOrdProp(Ref, Info, Ranged(Data^.MinValue, VclEnumMax(Info^.PropType, Data^.MaxValue)));
    tkInteger:
      if IsColorProp(Info) then
        SetOrdProp(Ref, Info, VclToLclColor(Ranged(Data^.MinValue, Data^.MaxValue)))
      else
        SetOrdProp(Ref, Info, Ranged(Data^.MinValue, Data^.MaxValue));
    tkSet: // BORDERICONS, FONT.STYLE as bit masks (as in the help)
      SetOrdProp(Ref, Info, Ranged(0,
        (Int64(1) shl (GetTypeData(Data^.CompType)^.MaxValue + 1)) - 1));
    tkChar:
      SetOrdProp(Ref, Info, Ord((TextArg(Script, Value) + #0)[1]));
    tkString, tkLString, tkAString:
      SetStrProp(Ref, Info, TextArg(Script, Value));
    tkInt64, tkQWord:
      SetInt64Prop(Ref, Info, Ranged(Data^.MinInt64Value, Data^.MaxInt64Value));
    tkMethod:
      SetEvent;
  else
    UnknownProp(PropName, C);
  end;
end;

procedure SetProperty(Script: TCustomPlugin; C: TControl; const AName: string;
  const Value: TPluginVar);
var
  PropName: string;
  L: TStrings;

  // the ones that are not published; False: not one of them
  function SetOwn: Boolean;
  begin
    Result := True;
    if (C is TMemo) and (PropName = 'TEXT') then
      TMemo(C).Lines.Text := TextArg(Script, Value)
    else if (PropName = 'FOCUSED') and (C is TWinControl) then
    begin
      if NumArg(Script, Value) <> 0 then
        TWinControl(C).SetFocus;
    end
    else if (PropName = 'ITEMINDEX') and (C is TCustomListBox) then
      TCustomListBox(C).ItemIndex := NumArg(Script, Value)
    else if (PropName = 'ITEMINDEX') and (C is TComboBox) then
      TComboBox(C).ItemIndex := NumArg(Script, Value)
    else if (PropName = 'ITEMINDEX') and (C is TScriptRadioGroup) then
      TScriptRadioGroup(C).ItemIndex := NumArg(Script, Value)
    else if (PropName = 'MODALRESULT') and (C is TScriptForm) then
      TScriptForm(C).ModalResult := NumArg(Script, Value)
    else if (PropName = 'SELLENGTH') and (C is TCustomEdit) then
      TCustomEdit(C).SelLength := NumArg(Script, Value)
    else if (PropName = 'SELLENGTH') and (C is TCustomComboBox) then
      TCustomComboBox(C).SelLength := NumArg(Script, Value)
    else if (PropName = 'SELSTART') and (C is TCustomEdit) then
      TCustomEdit(C).SelStart := NumArg(Script, Value)
    else if (PropName = 'SELSTART') and (C is TCustomComboBox) then
      TCustomComboBox(C).SelStart := NumArg(Script, Value)
    else if (PropName = 'SELTEXT') and (C is TCustomEdit) then
      TCustomEdit(C).SelText := TextArg(Script, Value)
    else if (PropName = 'SELTEXT') and (C is TCustomComboBox) then
      TCustomComboBox(C).SelText := TextArg(Script, Value)
    else
      Result := False;
  end;

begin
  PropName := PropNameOf(AName, C);
  if MatchStr(PropName, WINDOW_FIXED) then
    NoToolWindow(C, PropName);
  if PropName = 'ITEMS' then
  begin
    L := ItemsOf(C);
    if L = nil then
      UnknownProp(PropName, C);
    L.BeginUpdate;
    try
      if C is TMemo then
        TMemo(C).Text := TextArg(Script, Value)
      else
        L.Text := TextArg(Script, Value);
    finally
      L.EndUpdate;
    end;
    Exit;
  end;
  if not SetOwn then
    SetPublished(Script, C, PropName, Value);
  if (PropName = 'CAPTION') and IsToolWindow(C) then
    TScriptWindow(C.Owner).Caption := TScriptForm(C).Caption;
  VclAdjust(C);
end;

procedure GetPublished(C: TControl; const PropName: string; var Res: TPluginVar);
var
  Ref: TObject;
  Info: PPropInfo;
  M: TMethod;
begin
  Ref := NeedPublished(C, PropName, Info);
  case Info^.PropType^.Kind of
    tkInteger:
      if IsColorProp(Info) then
        SetInt(Res, LclToVclColor(GetOrdProp(Ref, Info), Ref))
      else
        SetInt(Res, GetOrdProp(Ref, Info));
    tkSet, tkEnumeration, tkBool:
      SetInt(Res, GetOrdProp(Ref, Info));
    tkChar:
      SetText(Res, Char(GetOrdProp(Ref, Info)));
    tkString, tkLString, tkAString:
      SetText(Res, GetStrProp(Ref, Info));
    tkInt64, tkQWord:
      SetInt(Res, GetInt64Prop(Ref, Info));
    tkMethod:
      begin
        M := GetMethodProp(Ref, Info);
        if (M.Code = @TLabelCall.Fire) or (M.Code = @TLabelCall.FireDouble) then
          SetText(Res, TLabelCall(M.Data).LabelName)
        else
          SetText(Res, '');
      end;
  else
    UnknownProp(PropName, C);
  end;
end;

procedure GetProperty(C: TControl; const AName: string; var Res: TPluginVar);
var
  PropName: string;
  L: TStrings;
begin
  PropName := PropNameOf(AName, C);
  L := ItemsOf(C);
  if (C is TMemo) and (PropName = 'TEXT') then
    SetText(Res, TMemo(C).Lines.Text)
  else if (PropName = 'FOCUSED') and (C is TWinControl) then
    SetInt(Res, Ord(TWinControl(C).Focused))
  else if (PropName = 'ITEMINDEX') and (C is TCustomListBox) then
    SetInt(Res, TCustomListBox(C).ItemIndex)
  else if (PropName = 'ITEMINDEX') and (C is TComboBox) then
    SetInt(Res, TComboBox(C).ItemIndex)
  else if (PropName = 'ITEMINDEX') and (C is TScriptRadioGroup) then
    SetInt(Res, TScriptRadioGroup(C).ItemIndex)
  else if (PropName = 'ITEMS') and (C is TMemo) then
    SetText(Res, TMemo(C).Text)
  else if (PropName = 'ITEMS') and (L <> nil) then
    SetText(Res, L.Text)
  else if (PropName = 'MODALRESULT') and (C is TScriptForm) then
    SetInt(Res, TScriptForm(C).ModalResult)
  else if (PropName = 'SELCOUNT') and (C is TCustomListBox) then
  begin
    if TCustomListBox(C).MultiSelect then
      SetInt(Res, TCustomListBox(C).SelCount)
    else
      SetInt(Res, -1); // vcl LB_GETSELCOUNT gives LB_ERR
  end
  else if (PropName = 'SELLENGTH') and (C is TCustomEdit) then
    SetInt(Res, TCustomEdit(C).SelLength)
  else if (PropName = 'SELLENGTH') and (C is TCustomComboBox) then
    SetInt(Res, TCustomComboBox(C).SelLength)
  else if (PropName = 'SELSTART') and (C is TCustomEdit) then
    SetInt(Res, TCustomEdit(C).SelStart)
  else if (PropName = 'SELSTART') and (C is TCustomComboBox) then
    SetInt(Res, TCustomComboBox(C).SelStart)
  else if (PropName = 'SELTEXT') and (C is TCustomEdit) then
    SetText(Res, TCustomEdit(C).SelText)
  else if (PropName = 'SELTEXT') and (C is TCustomComboBox) then
    SetText(Res, TCustomComboBox(C).SelText)
  else
    GetPublished(C, PropName, Res);
end;

{ the functions }

// class, name [, property, value]...
// nil: not known
function ControlClass(const Kind: string): TControlClass;
var
  K: TControlClass;
begin
  Result := nil;
  for K in SCRIPT_CONTROLS do
    if SameText(K.ClassName, 'TScript' + Kind) then
      Result := K;
end;

function ClassProblem(const Name: string): string;
begin
  Result := '';
  if ControlClass(Name) = nil then
    Result := Format(STR_GUI_UNKNOWN_CLASS, [Name]);
end;

procedure GuiCreate(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path, Kind, Name: string;
  Root, Parent, C: TControl;
  Cls: TControlClass;
  i: Integer;
begin
  if Odd(Length(Args)) then
    Script.FuncParamCountError('GUICREATE', Script.ErrorLine);
  Kind := TextArg(Script, Args[0]);
  Path := TextArg(Script, Args[1]);
  if M.Find(Path, Root, Parent, Name) <> nil then
    raise Exception.CreateFmt(STR_GUI_CONTROL_EXISTS, [Path]);
  Cls := ControlClass(Kind);
  if Cls = nil then
    raise Exception.CreateFmt(STR_GUI_UNKNOWN_CLASS, [Kind]);
  C := Cls.Create(Root);
  try
    CheckComponentName(Name);
    C.Name := Name;
    if Root = nil then
      M.FRoots.Add(C)
    else if Parent is TWinControl then
      C.Parent := TWinControl(Parent);
    VclAdjust(C);
    i := 2;
    while i < High(Args) do
    begin
      SetProperty(Script, C, TextArg(Script, Args[i]), Args[i + 1]);
      Inc(i, 2);
    end;
    // it is set after the form was made
    if (C is TForm) and Assigned(TForm(C).OnCreate) then
      TForm(C).OnCreate(C);
  except
    M.FRoots.Remove(C);
    C.Free;
    raise;
  end;
  SetHandle(Res, C);
end;

// a missing form in "X.Y" is no error
procedure GuiExists(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path, Name: string;
  Root, Parent, C: TControl;
begin
  Path := TextArg(Script, Args[0]);
  try
    C := M.Find(Path, Root, Parent, Name);
  except
    C := nil;
  end;
  if C = nil then
    SetInt(Res, 0)
  else
    SetHandle(Res, C);
end;

procedure GuiDestroy(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  C: TControl;
begin
  C := M.Need(TextArg(Script, Args[0]));
  NoToolWindow(C, 'GUIDESTROY');
  M.FRoots.Remove(C);
  C.Free;
  SetInt(Res, 1);
end;

procedure GuiShowModal(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path: string;
  C: TControl;
begin
  Path := TextArg(Script, Args[0]);
  C := M.Need(Path);
  if not (C is TScriptForm) then
    Script.TypeMismatchError;
  NoToolWindow(C, 'GUISHOWMODAL');
  if ScriptNoDialog('GUISHOWMODAL ' + Path) then
    SetInt(Res, mrCancel)
  else
    SetInt(Res, TScriptForm(C).ShowModal);
end;

procedure GuiProcessMessages(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  Application.ProcessMessages;
  SetInt(Res, 1);
end;

procedure GuiSetProp(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  PropName: string;
begin
  PropName := TextArg(Script, Args[1]);
  SetProperty(Script, M.Need(TextArg(Script, Args[0])), PropName, Args[2]);
  SetInt(Res, 1);
end;

procedure GuiGetProp(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  PropName: string;
begin
  PropName := TextArg(Script, Args[1]);
  GetProperty(M.Need(TextArg(Script, Args[0])), PropName, Res);
end;

// the element and its list
function NeedItems(M: TScriptForms; Script: TCustomPlugin; const Path: string; out C: TControl): TStrings;
begin
  C := M.Need(Path);
  Result := ItemsOf(C);
  if Result = nil then
    raise Exception.CreateFmt(STR_GUI_NO_ITEMS, [Path]);
end;

// the same error for every kind of list
procedure CheckItem(Index: Int64; Count: Integer; const Path: string);
begin
  if (Index < 0) or (Index >= Count) then
    raise Exception.CreateFmt(STR_GUI_ITEM_INDEX, [Index, Path]);
end;

// element, index
procedure GuiGetItem(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path: string;
  Index: Int64;
  C: TControl;
  L: TStrings;
begin
  Path := TextArg(Script, Args[0]);
  Index := NumArg(Script, Args[1]);
  L := NeedItems(M, Script, Path, C);
  CheckItem(Index, L.Count, Path);
  SetText(Res, ListGet(C, L, Index));
end;

// element, index, text
procedure GuiSetItem(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path, Value: string;
  Index: Int64;
  C: TControl;
  L: TStrings;
begin
  Path := TextArg(Script, Args[0]);
  Index := NumArg(Script, Args[1]);
  Value := TextArg(Script, Args[2]);
  L := NeedItems(M, Script, Path, C);
  CheckItem(Index, L.Count, Path);
  ListPut(C, L, Index, Value);
  SetInt(Res, 1);
end;

// element, index
procedure GuiDeleteItem(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path: string;
  Index: Int64;
  C: TControl;
  L: TStrings;
begin
  Path := TextArg(Script, Args[0]);
  Index := NumArg(Script, Args[1]);
  L := NeedItems(M, Script, Path, C);
  CheckItem(Index, L.Count, Path);
  ListDelete(C, L, Index);
  SetInt(Res, 1);
end;

// element, text [, index]; -1 appends
procedure GuiAddItem(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path, Value: string;
  Index: Int64;
  C: TControl;
  L: TStrings;
begin
  Path := TextArg(Script, Args[0]);
  Value := TextArg(Script, Args[1]);
  Index := -1;
  if Length(Args) > 2 then
    Index := NumArg(Script, Args[2]);
  L := NeedItems(M, Script, Path, C);
  if Index <> -1 then
    CheckItem(Index, L.Count + 1, Path);
  ListInsert(C, L, Index, Value);
  SetInt(Res, 1);
end;

procedure GuiGetItemCount(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  C: TControl;
begin
  SetInt(Res, NeedItems(M, Script, TextArg(Script, Args[0]), C).Count);
end;

function NeedListBox(M: TScriptForms; const Path: string; Index: Integer): TListBox;
var
  C: TControl;
begin
  C := M.Need(Path);
  if not (C is TListBox) then
    raise Exception.CreateFmt(STR_GUI_NO_ITEMS, [Path]);
  Result := TListBox(C);
  CheckListIndex(Result.Items, Index);
end;

// element, index
procedure GuiItemSelected(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path: string;
  Index: Integer;
begin
  Path := TextArg(Script, Args[0]);
  Index := NumArg(Script, Args[1]);
  SetInt(Res, Ord(NeedListBox(M, Path, Index).Selected[Index]));
end;

// element, index, on
procedure GuiSelectItem(M: TScriptForms; Script: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Path: string;
  Index: Integer;
  Selected: Boolean;
begin
  Path := TextArg(Script, Args[0]);
  Index := NumArg(Script, Args[1]);
  Selected := NumArg(Script, Args[2]) <> 0;
  NeedListBox(M, Path, Index).Selected[Index] := Selected;
  SetInt(Res, 1);
end;

const
  FUNCS: array[0..13] of TGuiEntry = (
    (Name: 'GUICREATE'; MinP: 2; MaxP: -1; Kind: vkLongWord; Proc: GuiCreate),
    (Name: 'GUIDESTROY'; MinP: 1; MaxP: 1; Kind: vkLongWord; Proc: GuiDestroy),
    (Name: 'GUIEXISTS'; MinP: 1; MaxP: 1; Kind: vkLongWord; Proc: GuiExists),
    (Name: 'GUISHOWMODAL'; MinP: 1; MaxP: 1; Kind: vkLongWord; Proc: GuiShowModal),
    (Name: 'GUIPROCESSMESSAGES'; MinP: 0; MaxP: -1; Kind: vkLongWord; Proc: GuiProcessMessages),
    (Name: 'GUIGETPROP'; MinP: 2; MaxP: 2; Kind: vk_Unknown; Proc: GuiGetProp),
    (Name: 'GUISETPROP'; MinP: 3; MaxP: 3; Kind: vkLongWord; Proc: GuiSetProp),
    (Name: 'GUIGETITEMCOUNT'; MinP: 1; MaxP: 1; Kind: vkLongWord; Proc: GuiGetItemCount),
    (Name: 'GUIGETITEM'; MinP: 2; MaxP: 2; Kind: vkText; Proc: GuiGetItem),
    (Name: 'GUISETITEM'; MinP: 3; MaxP: 3; Kind: vkLongWord; Proc: GuiSetItem),
    (Name: 'GUIADDITEM'; MinP: 2; MaxP: 3; Kind: vkLongWord; Proc: GuiAddItem),
    (Name: 'GUIDELETEITEM'; MinP: 2; MaxP: 2; Kind: vkLongWord; Proc: GuiDeleteItem),
    (Name: 'GUIITEMSELECTED'; MinP: 2; MaxP: 2; Kind: vkLongWord; Proc: GuiItemSelected),
    (Name: 'GUISELECTITEM'; MinP: 3; MaxP: 3; Kind: vkLongWord; Proc: GuiSelectItem));

{ TScriptForms }

class function TScriptForms.Name: string;
begin
  Result := 'scriptforms';
end;

procedure TScriptForms.Start;
var
  i: Integer;
  F: TGuiFunc;
begin
  FRoots := TFPList.Create;
  SetLength(FFuncs, Length(FUNCS));
  for i := 0 to High(FUNCS) do
  begin
    F := TGuiFunc.Create;
    F.Module := Self;
    F.Entry := FUNCS[i];
    FFuncs[i] := F;
  end;
  AddThemeListener(ScriptFormsThemeChanged);
end;

procedure TScriptForms.Stop;
var
  C: TControl;
  F: TObject;
begin
  RemoveThemeListener(ScriptFormsThemeChanged);
  while FRoots.Count > 0 do
  begin
    C := TControl(FRoots.Last);
    FRoots.Delete(FRoots.Count - 1);
    C.Free;
  end;
  FreeAndNil(FRoots);
  for F in FFuncs do
    F.Free;
  FFuncs := nil;
end;

procedure TScriptForms.AddFunctions(Script: TCustomPlugin);
var
  F: TObject;
begin
  // the events call labels, only a script has them
  if not (Script is TScript) then
    Exit;
  for F in FFuncs do
    with TGuiFunc(F) do
      Script.AddExtFunc(Entry.Name, Entry.MinP, Entry.MaxP, Entry.Kind, Get, nil, [ceUiControl]);
end;

function TScriptForms.FindRoot(const AName: string): TControl;
var
  i: Integer;
begin
  if (AName = SCRIPT_WINDOW_ROOT) and (ScriptEvents <> nil) then
  begin
    Result := ScriptEvents.WindowOf(FCaller);
    if Result <> nil then
      Exit;
  end;
  for i := 0 to FRoots.Count - 1 do
  begin
    Result := TControl(FRoots[i]);
    if Result.Name = AName then
      Exit;
  end;
  Result := nil;
end;

function TScriptForms.Find(const Path: string; out Root, Parent: TControl;
  out Name: string): TControl;
var
  L: TStringList;
  ParentName: string;

  function Child(const AName: string): TControl;
  var
    C: TComponent;
  begin
    C := Root.FindComponent(AName);
    if C is TControl then
      Result := TControl(C)
    else
      Result := nil;
  end;

begin
  Root := nil;
  Parent := nil;
  Name := '';
  ParentName := '';
  L := TStringList.Create;
  try
    L.Delimiter := '.';
    L.DelimitedText := Path;
    if L.Count > 0 then
      Name := L[L.Count - 1];
    if L.Count > 1 then
    begin
      Root := FindRoot(L[0]);
      if (Root = nil) and (L[0] <> '') then
        raise Exception.CreateFmt(STR_GUI_ROOT_MISSING, [L[0]]);
    end;
    if L.Count > 2 then
      ParentName := L[L.Count - 2];
  finally
    L.Free;
  end;
  Parent := Root;
  if ParentName <> '' then
  begin
    Parent := nil;
    if Root <> nil then
      Parent := Child(ParentName);
    if Parent = nil then
      raise Exception.CreateFmt(STR_GUI_PARENT_MISSING, [ParentName]);
  end;
  if Name = '' then
    raise Exception.Create(STR_GUI_NONAME);
  if Root = nil then
    Result := FindRoot(Name)
  else
    Result := Child(Name);
end;

function TScriptForms.Need(const Path: string): TControl;
var
  Root, Parent: TControl;
  AName: string;
begin
  Result := Find(Path, Root, Parent, AName);
  if Result = nil then
    raise Exception.CreateFmt(STR_GUI_CONTROL_MISSING, [Path]);
end;

initialization
  RegisterModule(TScriptForms);
  RegisterNameCheck('GUICREATE', ClassProblem);

end.
