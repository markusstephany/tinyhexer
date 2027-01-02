(*
  Tiny Hexer - the controls of the forms of scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the elements GUICREATE makes. what the vcl (delphi 2006), with which the
  scripts were written, did differently from the lcl is balanced here:
  published properties, color values, value ranges, default sizes, the window
  of a form and the message texts.
*)
unit uScriptControls;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, TypInfo, Contnrs, Controls, Forms, StdCtrls, ExtCtrls, Graphics,
  LCLType, LMessages, THAccessible, THButtons, THFields;

type
  TScriptForm = class(TForm)
  private
    FOnEnter: TNotifyEvent;
    FOnExit: TNotifyEvent;
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
    FOnClose: TNotifyEvent;
    FHandlers: TObjectList;
    function FrameSize: TSize;
    function GetVclWidth: Integer;
    procedure SetVclWidth(Value: Integer);
    function GetVclHeight: Integer;
    procedure SetVclHeight(Value: Integer);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure DoShow; override;
    procedure Activate; override;
    procedure Deactivate; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure DoClose(var Action: TCloseAction); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure FixVclStyle;
    { what the events of the form and its controls call. they live as long as
      the form: controls still fire while it is freed }
    property Handlers: TObjectList read FHandlers;
  published
    property OnEnter: TNotifyEvent read FOnEnter write FOnEnter;
    property OnExit: TNotifyEvent read FOnExit write FOnExit;
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
    property OnClose: TNotifyEvent read FOnClose write FOnClose;
    property Width: Integer read GetVclWidth write SetVclWidth; // with frame like the vcl
    property Height: Integer read GetVclHeight write SetVclHeight;
  end;

  TScriptComboBox = class(TTHComboBox)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure LMSelChange(var Msg); message LM_SELCHANGE;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
  end;

  TScriptListBox = class(TTHListBox)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
  end;

  TScriptEdit = class(TTHEdit)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
    FVclAutoSize: Boolean;
    procedure SetVclAutoSize(Value: Boolean);
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure FontChanged(Sender: TObject); override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure VclAdjustHeight;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
    property AutoSize: Boolean read FVclAutoSize write SetVclAutoSize default True;
  end;

  TScriptButton = class(TTHButton)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
    property Align;
    property WordWrap;
  end;

  TScriptCheckBox = class(TCheckBox)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
    FWordWrap: Boolean;
    procedure SetWordWrap(Value: Boolean);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    class function GetControlClassDefaultSize: TSize; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
    property WordWrap: Boolean read FWordWrap write SetWordWrap default False;
  end;

  { a heading over its controls, without a frame like the sections of the
    windows of the program }
  TScriptGroupBox = class(TCustomControl)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure WMEraseBkgnd(var Msg: TLMEraseBkgnd); message LM_ERASEBKGND;
    procedure WMUpdateUIState(var Message: TLMessage); message WM_UPDATEUISTATE;
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure TextChanged; override;
    function DialogChar(var Message: TLMKey): Boolean; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
    property Align;
    property Caption;
    property Color;
    property Enabled;
    property Font;
    property ParentColor;
    property ParentFont;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnEnter;
    property OnExit;
  end;

  TScriptRadioButton = class(TRadioButton)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
    FWordWrap: Boolean;
    procedure SetWordWrap(Value: Boolean);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    class function GetControlClassDefaultSize: TSize; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
    property WordWrap: Boolean read FWordWrap write SetWordWrap default False;
  end;

  TScriptMemo = class(TTHMemo)
  private
    FKey: Word;
    FShift: Word;
    FOnKey: TNotifyEvent;
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  published
    property OnKey: TNotifyEvent read FOnKey write FOnKey;
    property Key: word read FKey write FKey;
    property Shift: word read FShift write FShift;
  end;

  TScriptRadioGroup = class(TScriptGroupBox)
  private
    FItems: TStringList;
    FButtons: TFPList; // one for each item
    FColumns: Integer;
    FItemIndex: Integer;
    FUpdating: Boolean;
    function GetItems: TStrings;
    procedure SetColumns(Value: Integer);
    procedure SetItemIndex(Value: Integer);
    procedure ItemsChanged(Sender: TObject);
    procedure ButtonChange(Sender: TObject);
    procedure ButtonKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    procedure ShowIndex;
    function PerColumn: Integer;
    // the item an arrow key goes to
    function Neighbour(AKey: Word): Integer;
  protected
    procedure AlignControls(AControl: TControl; var RemainingClientRect: TRect); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function ButtonBounds(Index: Integer): TRect;
    property Items: TStrings read GetItems;
    // -1: none. OnClick comes with each change, also by the script
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
  published
    property Columns: Integer read FColumns write SetColumns;
  end;

  TScriptStatic = class(TLabel)
  private
    FVclAutoSize: Boolean;
    procedure SetVclAutoSize(Value: Boolean);
  protected
    class function GetControlClassDefaultSize: TSize; override;
    procedure FontChanged(Sender: TObject); override;
    procedure TextChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure VclAdjustBounds;
  published
    property AutoSize: Boolean read FVclAutoSize write SetVclAutoSize default True;
  end;

const
  // GUICREATE takes the name after TScript
  SCRIPT_CONTROLS: array[0..10] of TControlClass = (TScriptForm, TScriptStatic,
    TScriptEdit, TScriptButton, TScriptCheckBox, TScriptRadioButton,
    TScriptComboBox, TScriptListBox, TScriptMemo, TScriptGroupBox,
    TScriptRadioGroup);

// the vcl class of C publishes it; PropName in upper case
function VclHasProp(C: TControl; const PropName: string): Boolean;
function IsColorProp(P: PPropInfo): Boolean;
function VclToLclColor(V: Int64): Int64;
function LclToVclColor(C: TColor; Ctl: TObject): Int64;
// SHIFT in the events
function EventShift: Word;
function VclEnumMax(T: PTypeInfo; LclMax: Integer): Integer;
procedure SetVclEnumProp(Instance: TObject; PropInfo: PPropInfo; const Value: string);
procedure CheckComponentName(const Name: string);
procedure VclAdjust(C: TControl);
// the entries of a list
procedure CheckListIndex(L: TStrings; Index: Integer);
function ListGet(C: TControl; L: TStrings; Index: Integer): string;
procedure ListPut(C: TControl; L: TStrings; Index: Integer; const S: string);
procedure ListDelete(C: TControl; L: TStrings; Index: Integer);
procedure ListInsert(C: TControl; L: TStrings; Index: Integer; const S: string);
// listener of the theme (THThemeCore)
procedure ScriptFormsThemeChanged(Dark, WasDark: Boolean);

implementation

uses
  Math, THThemeApply, THThemeCore, THDrawUtils;

const
  SVclInvalidPropertyElement = 'Invalid property element: %s';
  SVclInvalidName = '''''%s'''' is not a valid component name';
  SVclListIndexError = 'List index out of bounds (%d)';
  SVclInsertLineError = 'Unable to insert a line';

  { what the vcl classes publish, as far as the three name lists reach. the
    search goes via the rtti; the lcl publishes partly more (TMemo.Text ...),
    partly with other types. every name is enclosed in two blanks. }
  VclCommon = ' ALIGN COLOR ENABLED FONT.COLOR FONT.HEIGHT FONT.NAME FONT.STYLE HEIGHT LEFT' +
    ' PARENTFONT TAG TOP VISIBLE WIDTH ONENTER ONEXIT ONKEY KEY SHIFT ';
  VclFormProps = VclCommon + 'AUTOSIZE BORDERICONS BORDERSTYLE CAPTION CLIENTHEIGHT' +
    ' CLIENTWIDTH POSITION WINDOWSTATE ONCLICK ONCLOSE ONCREATE ONDBLCLICK ONDESTROY' +
    ' ONHIDE ONSHOW ';
  VclComboProps = VclCommon + 'MAXLENGTH PARENTCOLOR STYLE TEXT ONCHANGE ONCLICK' +
    ' ONDBLCLICK ONSELECT ';
  VclListProps = VclCommon + 'BORDERSTYLE COLUMNS MULTISELECT PARENTCOLOR STYLE ONCLICK' +
    ' ONDBLCLICK ';
  VclEditProps = VclCommon + 'AUTOSELECT AUTOSIZE BORDERSTYLE HIDESELECTION MAXLENGTH' +
    ' PARENTCOLOR PASSWORDCHAR READONLY TEXT ONCHANGE ONCLICK ONDBLCLICK ';
  VclButtonProps = ' ALIGN ENABLED FONT.COLOR FONT.HEIGHT FONT.NAME FONT.STYLE HEIGHT' +
    ' LEFT PARENTFONT TAG TOP VISIBLE WIDTH ONENTER ONEXIT ONKEY KEY SHIFT CANCEL CAPTION' +
    ' DEFAULT WORDWRAP MODALRESULT ONCLICK ';
  VclCheckProps = VclCommon + 'ALLOWGRAYED CAPTION CHECKED PARENTCOLOR STATE WORDWRAP' +
    ' ONCLICK ';
  VclGroupProps = VclCommon + 'CAPTION PARENTCOLOR ONCLICK ONDBLCLICK ';
  VclRadioProps = VclCommon + 'CAPTION CHECKED PARENTCOLOR WORDWRAP ONCLICK ONDBLCLICK ';
  VclMemoProps = VclCommon + 'BORDERSTYLE HIDESELECTION MAXLENGTH PARENTCOLOR READONLY' +
    ' SCROLLBARS TEXT WORDWRAP ONCHANGE ONCLICK ONDBLCLICK '; // TEXT as in the help
  VclRadioGroupProps = VclCommon + 'CAPTION COLUMNS PARENTCOLOR ONCLICK ';
  VclStaticProps = ' ALIGN AUTOSIZE CAPTION COLOR ENABLED FONT.COLOR FONT.HEIGHT' +
    ' FONT.NAME FONT.STYLE HEIGHT LAYOUT LEFT PARENTCOLOR PARENTFONT TAG TOP TRANSPARENT' +
    ' VISIBLE WIDTH WORDWRAP ONCLICK ONDBLCLICK ';

// the owner of the forms
function MainWindow: HWND;
begin
  if (Application.MainForm <> nil) and Application.MainForm.HandleAllocated then
    Result := Application.MainForm.Handle
  else
    Result := 0;
end;

// at the time of the message that is handled now
function EventShift: Word;
const
  KEYS: array[0..5] of Word = (VK_SHIFT, VK_MENU, VK_CONTROL, VK_LBUTTON, VK_RBUTTON, VK_MBUTTON);
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(KEYS) do
    if GetKeyState(KEYS[i]) < 0 then
      Result := Result or (1 shl i);
end;

// the script may change the key in its event
procedure FireKey(Sender: TObject; OnKey: TNotifyEvent; var KeyProp, AKey: Word);
begin
  if not Assigned(OnKey) then
    Exit;
  KeyProp := AKey;
  OnKey(Sender);
  AKey := KeyProp;
end;

{ font height like TCustomEdit.AdjustHeight of the vcl }
function FontTextHeight(F: TFont): Integer;
var
  DC: HDC;
  Old: HGDIOBJ;
  TM: Windows.TTextMetric;
begin
  DC := GetDC(0);
  try
    Old := SelectObject(DC, F.Reference.Handle);
    GetTextMetrics(DC, TM);
    SelectObject(DC, Old);
  finally
    ReleaseDC(0, DC);
  end;
  Result := TM.tmHeight;
end;

{ TScriptForm }

constructor TScriptForm.Create(AOwner: TComponent);
begin
  FHandlers := TObjectList.Create;
  CreateNew(AOwner);
  // the main window becomes owner in CreateParams. font, color and position
  // of the vcl
  Font.Name := 'Tahoma';
  Font.Height := -MulDiv(8, Screen.PixelsPerInch, 72);
  Font.Color := clWindowText;
  Color := clBtnFace;
  Position := poDefaultPosOnly;
  // with pmNone the lcl recreates the window in ShowModal (new handle,
  // pending messages get lost); the vcl keeps it
  PopupMode := pmExplicit;
end;

destructor TScriptForm.Destroy;
begin
  inherited;
  FHandlers.Free;
end;

procedure TScriptForm.Activate;
begin
  inherited;
  if Visible then
    BringToFront;
  if Assigned(FOnEnter) then
    FOnEnter(self);
end;

procedure TScriptForm.Deactivate;
begin
  inherited;
  if Assigned(FOnExit) then
    FOnExit(self);
end;

procedure TScriptForm.DoClose(var Action: TCloseAction);
begin
  inherited;
  if Assigned(FOnClose) then
    FOnClose(self);
end;

procedure TScriptForm.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptComboBox }

procedure TScriptComboBox.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

// a selection by the user fires OnClick like in the vcl, the lcl only fires
// OnChange and OnSelect
procedure TScriptComboBox.LMSelChange(var Msg);
begin
  Click;
  inherited;
end;

{ TScriptListBox }

procedure TScriptListBox.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptEdit }

procedure TScriptEdit.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptButton }

constructor TScriptButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csSetCaption]; // without a caption it shows its name
  with GetControlClassDefaultSize do
    SetInitialBounds(0, 0, CX, CY);
end;

// the script first: return and space are taken by the button
procedure TScriptButton.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  FireKey(Self, FOnKey, FKey, AKey);
  inherited;
end;

{ TScriptCheckBox }

procedure TScriptCheckBox.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptGroupBox }

constructor TScriptGroupBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csAcceptsControls, csSetCaption, csClickEvents, csDoubleClicks];
  with GetControlClassDefaultSize do
    SetInitialBounds(0, 0, cx, cy);
end;

procedure TScriptGroupBox.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe);
end;

procedure TScriptGroupBox.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_GROUPING;
end;

// Paint fills everything
procedure TScriptGroupBox.WMEraseBkgnd(var Msg: TLMEraseBkgnd);
begin
  Msg.Result := 1;
end;

// alt was pressed: shows the underlined letter
procedure TScriptGroupBox.WMUpdateUIState(var Message: TLMessage);
begin
  inherited;
  Invalidate;
end;

procedure TScriptGroupBox.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

// in the normal size: scripts have only the height of the old caption for it
procedure TScriptGroupBox.Paint;
var
  R: TRect;
  W: UnicodeString;
  Flags: UINT;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := GetColorResolvingParent;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  Canvas.Font.Style := Font.Style + [fsBold];
  if not IsEnabled then
    Canvas.Font.Color := THTheme.TextDisabled;
  Flags := DT_LEFT or DT_TOP or DT_SINGLELINE or DT_END_ELLIPSIS;
  if not AccelCuesOf(Self) then
    Flags := Flags or DT_HIDEPREFIX;
  R := ClientRect;
  W := UTF8Decode(Caption);
  DrawTextW(Canvas.Handle, PWideChar(W), Length(W), R, Flags);
end;

// the letter behind & goes to the first control
function TScriptGroupBox.DialogChar(var Message: TLMKey): Boolean;
begin
  if IsAccel(Message.CharCode, Caption) and CanFocus then
  begin
    SelectFirst;
    Result := True;
  end
  else
    Result := inherited DialogChar(Message);
end;

procedure TScriptGroupBox.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptRadioButton }

procedure TScriptRadioButton.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptMemo }

procedure TScriptMemo.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;
  FireKey(Self, FOnKey, FKey, AKey);
end;

{ TScriptRadioGroup }

constructor TScriptRadioGroup.Create(AOwner: TComponent);
begin
  FItems := TStringList.Create;
  FButtons := TFPList.Create;
  FColumns := 1;
  FItemIndex := -1;
  inherited Create(AOwner);
  ControlStyle := ControlStyle - [csClickEvents]; // only by the buttons
  FItems.OnChange := ItemsChanged;
end;

destructor TScriptRadioGroup.Destroy;
begin
  inherited Destroy; // the buttons, too
  FButtons.Free;
  FItems.Free;
end;

function TScriptRadioGroup.GetItems: TStrings;
begin
  Result := FItems;
end;

procedure TScriptRadioGroup.ItemsChanged(Sender: TObject);
var
  i: Integer;
  B: TRadioButton;
begin
  while FButtons.Count > FItems.Count do
  begin
    TRadioButton(FButtons.Last).Free;
    FButtons.Delete(FButtons.Count - 1);
  end;
  while FButtons.Count < FItems.Count do
  begin
    B := TRadioButton.Create(Self);
    B.AutoSize := False;
    B.OnChange := ButtonChange;
    B.OnKeyDown := ButtonKeyDown;
    B.Parent := Self;
    FButtons.Add(B);
  end;
  for i := 0 to FItems.Count - 1 do
    TRadioButton(FButtons[i]).Caption := FItems[i];
  if FItemIndex >= FItems.Count then
    FItemIndex := FItems.Count - 1;
  ShowIndex;
  Realign;
end;

// tab goes to the chosen button, without one to the first
procedure TScriptRadioGroup.ShowIndex;
var
  i: Integer;
begin
  FUpdating := True;
  try
    for i := 0 to FButtons.Count - 1 do
      with TRadioButton(FButtons[i]) do
      begin
        Checked := i = FItemIndex;
        TabStop := i = Max(FItemIndex, 0);
      end;
  finally
    FUpdating := False;
  end;
end;

procedure TScriptRadioGroup.SetItemIndex(Value: Integer);
begin
  if Value = FItemIndex then
    Exit;
  if (Value < -1) or (Value >= FItems.Count) then
    raise EStringListError.CreateFmt(SVclListIndexError, [Value]);
  FItemIndex := Value;
  ShowIndex;
  Click;
end;

procedure TScriptRadioGroup.ButtonChange(Sender: TObject);
begin
  if not FUpdating and TRadioButton(Sender).Checked then
    ItemIndex := FButtons.IndexOf(Sender);
end;

procedure TScriptRadioGroup.ButtonKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  if (AShift = []) and (AKey in [VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN]) then
  begin
    ItemIndex := Neighbour(AKey);
    // the script may have changed the items
    if (ItemIndex >= 0) and TRadioButton(FButtons[ItemIndex]).CanSetFocus then
      TRadioButton(FButtons[ItemIndex]).SetFocus;
    AKey := 0;
  end
  else
    KeyDown(AKey, AShift);
end;

function TScriptRadioGroup.PerColumn: Integer;
begin
  Result := (FItems.Count + FColumns - 1) div FColumns;
end;

// up and down along the columns, left and right along the rows
function TScriptRadioGroup.Neighbour(AKey: Word): Integer;
var
  Count, Step, Row, Column: Integer;
begin
  Count := FItems.Count;
  if AKey in [VK_LEFT, VK_UP] then
    Step := Count - 1
  else
    Step := 1;
  if FItemIndex < 0 then
    Exit(0);
  if AKey in [VK_UP, VK_DOWN] then
    Exit((FItemIndex + Step) mod Count);
  Result := FItemIndex;
  Row := Result mod PerColumn;
  Column := Result div PerColumn;
  repeat
    if Step = 1 then
      Inc(Column)
    else
      Dec(Column);
    if Column >= FColumns then
    begin
      Column := 0;
      Row := (Row + 1) mod PerColumn;
    end
    else if Column < 0 then
    begin
      Column := FColumns - 1;
      Row := (Row + PerColumn - 1) mod PerColumn;
    end;
    Result := Column * PerColumn + Row;
  until Result < Count;
end;

procedure TScriptRadioGroup.SetColumns(Value: Integer);
begin
  FColumns := Max(Value, 1);
  Realign;
end;

// by column in cells of equal size
function TScriptRadioGroup.ButtonBounds(Index: Integer): TRect;
var
  W, H, Room, Text: Integer;
begin
  W := (Width - 10) div FColumns;
  Text := FontTextHeight(Font);
  Room := Height - Text - 5;
  H := Room div PerColumn;
  Result := Bounds((Index div PerColumn) * W + 8,
    (Index mod PerColumn) * H + Text + 1 + (Room mod PerColumn) div 2, W, H);
end;

procedure TScriptRadioGroup.AlignControls(AControl: TControl; var RemainingClientRect: TRect);
var
  i: Integer;
begin
  inherited AlignControls(AControl, RemainingClientRect);
  if csDestroying in ComponentState then
    Exit;
  for i := 0 to FButtons.Count - 1 do
    TRadioButton(FButtons[i]).BoundsRect := ButtonBounds(i);
end;

{ balance of vcl and lcl }

function VclProps(C: TControl): string;
begin
  if C is TScriptForm then Result := VclFormProps
  else if C is TScriptComboBox then Result := VclComboProps
  else if C is TScriptListBox then Result := VclListProps
  else if C is TScriptEdit then Result := VclEditProps
  else if C is TScriptButton then Result := VclButtonProps
  else if C is TScriptCheckBox then Result := VclCheckProps
  else if C is TScriptRadioGroup then Result := VclRadioGroupProps
  else if C is TScriptGroupBox then Result := VclGroupProps
  else if C is TScriptRadioButton then Result := VclRadioProps
  else if C is TScriptMemo then Result := VclMemoProps
  else if C is TScriptStatic then Result := VclStaticProps
  else Result := '';
end;

function VclHasProp(C: TControl; const PropName: string): Boolean;
begin
  Result := Pos(' ' + PropName + ' ', VclProps(C)) > 0;
end;

function IsColorProp(P: PPropInfo): Boolean;
begin
  Result := SameText(P^.PropType^.Name, 'TColor') or
    SameText(P^.PropType^.Name, 'TGraphicsColor');
end;

{ system colors are $FF000000+n in the vcl, $80000000+n in the lcl }
function VclToLclColor(V: Int64): Int64;
begin
  if (V and $FFFFFF00) = $FF000000 then
    Result := (V and $FF) or $80000000
  else
    Result := V;
end;

function LclToVclColor(C: TColor; Ctl: TObject): Int64;
begin
  if C = clDefault then
  begin
    { the lcl knows "default color"; the vcl has fixed values there }
    if Ctl is TFont then
      C := clWindowText
    else if (Ctl is TCustomEdit) or (Ctl is TCustomListBox) or (Ctl is TCustomComboBox) then
      C := clWindow
    else
      C := clBtnFace;
  end;
  if (Cardinal(C) and $FFFFFF00) = $80000000 then
    Result := Int64(Cardinal(C) and $FF) or Int64($FFFFFFFFFF000000)
  else
    Result := LongInt(C);
end;

{ value range of the vcl enumeration, where the lcl has more values }
function VclEnumMax(T: PTypeInfo; LclMax: Integer): Integer;
begin
  if SameText(T^.Name, 'TPosition') then Result := 7               // up to poOwnerFormCenter
  else if SameText(T^.Name, 'TScrollStyle') then Result := 3       // up to ssBoth
  else if SameText(T^.Name, 'TComboBoxStyle') then Result := 4     // up to csOwnerDrawVariable
  else if SameText(T^.Name, 'TWindowState') then Result := 2       // up to wsMaximized
  else Result := LclMax;
end;

{ names of the vcl only, with the error text of the vcl }
procedure SetVclEnumProp(Instance: TObject; PropInfo: PPropInfo; const Value: string);
var
  LOrd: Integer;
begin
  LOrd := GetEnumValue(PropInfo^.PropType, Value);
  if (LOrd < 0) or
    (LOrd > VclEnumMax(PropInfo^.PropType, GetTypeData(PropInfo^.PropType)^.MaxValue)) then
    raise EPropertyError.CreateFmt(SVclInvalidPropertyElement, [Value]);
  SetOrdProp(Instance, PropInfo, LOrd);
end;

{ name check with the vcl text (fpc reports it differently) }
procedure CheckComponentName(const Name: string);
begin
  if (Name <> '') and not IsValidIdent(Name) then
    raise EComponentError.CreateFmt(SVclInvalidName, [Name]);
end;

{ default sizes of the vcl (delphi 2006), the lcl has its own }
function VclSize(W, H: Integer): TSize;
begin
  Result.cx := W;
  Result.cy := H;
end;

class function TScriptComboBox.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(145, 21);
end;

class function TScriptListBox.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(121, 97);
end;

class function TScriptButton.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(75, 25);
end;

class function TScriptCheckBox.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(97, 17);
end;

class function TScriptRadioButton.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(113, 17);
end;

class function TScriptGroupBox.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(185, 105);
end;

class function TScriptMemo.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(185, 89);
end;

class function TScriptEdit.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(121, 21);
end;

class function TScriptStatic.GetControlClassDefaultSize: TSize;
begin
  Result := VclSize(65, 17);
end;

{ WordWrap of the vcl for check box and radio button (BS_MULTILINE) }
procedure TScriptCheckBox.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  if FWordWrap then
    Params.Style := Params.Style or BS_MULTILINE;
end;

procedure TScriptCheckBox.SetWordWrap(Value: Boolean);
begin
  if FWordWrap <> Value then
  begin
    FWordWrap := Value;
    if HandleAllocated then
      RecreateWnd(Self);
  end;
end;

procedure TScriptRadioButton.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  if FWordWrap then
    Params.Style := Params.Style or BS_MULTILINE;
end;

procedure TScriptRadioButton.SetWordWrap(Value: Boolean);
begin
  if FWordWrap <> Value then
  begin
    FWordWrap := Value;
    if HandleAllocated then
      RecreateWnd(Self);
  end;
end;

{ check box and radio button have a fixed size in the vcl }
constructor TScriptCheckBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  inherited AutoSize := False;
end;

constructor TScriptRadioButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  inherited AutoSize := False;
end;

{ AutoSize of the vcl edit: only the height, by the font, at once }
constructor TScriptEdit.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  inherited AutoSize := False;
  FVclAutoSize := True;
end;

procedure TScriptEdit.VclAdjustHeight;
begin
  if FVclAutoSize and (BorderStyle <> bsNone) then
    Height := FontTextHeight(Font) + GetSystemMetrics(SM_CYBORDER) * 8;
end;

procedure TScriptEdit.SetVclAutoSize(Value: Boolean);
begin
  FVclAutoSize := Value;
  VclAdjustHeight;
end;

procedure TScriptEdit.FontChanged(Sender: TObject);
begin
  inherited FontChanged(Sender);
  VclAdjustHeight;
end;

{ AutoSize of the vcl label: at once, not only when showing }
constructor TScriptStatic.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  inherited AutoSize := False;
  FVclAutoSize := True;
end;

{ the lcl label needs the window handle of its parent to measure the text, this
  is called without a parent, too }
procedure TScriptStatic.VclAdjustBounds;
var
  DC: HDC;
  Old: HGDIOBJ;
  R: TRect;
  S: UnicodeString;
  Flags: UINT;
  NewLeft: Integer;
begin
  if not FVclAutoSize or (csLoading in ComponentState) then
    Exit;
  S := UTF8Decode(Caption);
  if S = '' then
    S := ' '; // the height of a line
  Flags := DT_CALCRECT or DT_EXPANDTABS;
  if WordWrap then
    Flags := Flags or DT_WORDBREAK;
  if not ShowAccelChar then
    Flags := Flags or DT_NOPREFIX;
  R := Rect(0, 0, Width, 0);
  DC := GetDC(0);
  try
    Old := SelectObject(DC, Font.Reference.Handle);
    Windows.DrawTextW(DC, PWideChar(S), Length(S), R, Flags);
    SelectObject(DC, Old);
  finally
    ReleaseDC(0, DC);
  end;
  if Caption = '' then
    R.Right := 0;
  NewLeft := Left;
  case Alignment of
    taRightJustify: Inc(NewLeft, Width - R.Right);
    taCenter: Inc(NewLeft, (Width - R.Right) div 2);
  end;
  SetBounds(NewLeft, Top, R.Right, R.Bottom);
end;

procedure TScriptStatic.SetVclAutoSize(Value: Boolean);
begin
  FVclAutoSize := Value;
  VclAdjustBounds;
end;

procedure TScriptStatic.FontChanged(Sender: TObject);
begin
  inherited FontChanged(Sender);
  VclAdjustBounds;
end;

procedure TScriptStatic.TextChanged;
begin
  inherited TextChanged;
  VclAdjustBounds;
end;

{ the vcl measures Width/Height of a form with frame, the lcl without }
function TScriptForm.FrameSize: TSize;
var
  WR, CR: TRect;
begin
  HandleNeeded;
  Windows.GetWindowRect(Handle, WR);
  Windows.GetClientRect(Handle, CR);
  Result.cx := (WR.Right - WR.Left) - (CR.Right - CR.Left);
  Result.cy := (WR.Bottom - WR.Top) - (CR.Bottom - CR.Top);
end;

function TScriptForm.GetVclWidth: Integer;
begin
  Result := inherited Width + FrameSize.cx;
end;

procedure TScriptForm.SetVclWidth(Value: Integer);
begin
  inherited Width := Value - FrameSize.cx;
end;

function TScriptForm.GetVclHeight: Integer;
begin
  Result := inherited Height + FrameSize.cy;
end;

procedure TScriptForm.SetVclHeight(Value: Integer);
begin
  inherited Height := Value - FrameSize.cy;
end;

{ owned by the main window, like the dialogs of the program: else it would go behind
  the tool windows (which the main window owns). without WS_CHILD: windows does
  not raise such a window when the user comes back over the task bar }
procedure TScriptForm.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  if (Parent = nil) and (MainWindow <> 0) then
    Params.WndParent := MainWindow;
end;

{ the layout stays as the script set it (font, sizes); the colours follow the
  design of tiny hexer: the system colours the lcl paints with come from the
  theme engine, the parts windows draws itself are switched here }
procedure TScriptForm.DoShow;
begin
  inherited DoShow;
  ApplyWindowTheme(Self);
end;

{ a switch between light and dark while a dialog of a script is open: the
  parts windows draws follow it both ways (also back to light), the colours
  are system colours and stay as the script set them (no theme store) }
procedure ScriptFormsThemeChanged(Dark, WasDark: Boolean);
var
  i: Integer;
  F: TCustomForm;
begin
  for i := 0 to Pred(Screen.CustomFormCount) do
  begin
    F := Screen.CustomForms[i];
    if (F is TScriptForm) and F.HandleAllocated then
      FollowThemeSwitch(F, Dark, WasDark);
  end;
end;

{ the lcl sets the window style again after CreateParams (CalcFormWindowFlags).
  like the vcl: bsSingle with maximize button (lcl: DefaultBorderIcons without
  biMaximize) }
procedure TScriptForm.CreateWnd;
begin
  inherited CreateWnd;
  FixVclStyle;
end;

procedure TScriptForm.FixVclStyle;
var
  St: LongInt;
begin
  if (BorderStyle <> bsSingle) or not HandleAllocated then
    Exit;
  St := GetWindowLong(Handle, GWL_STYLE);
  if St and WS_MAXIMIZEBOX <> 0 then
    Exit;
  SetWindowLong(Handle, GWL_STYLE, St or WS_MAXIMIZEBOX);
  SetWindowPos(Handle, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or
    SWP_NOACTIVATE or SWP_FRAMECHANGED);
end;

{ sizes of the vcl after setting a property }
procedure VclAdjust(C: TControl);
begin
  if C is TScriptStatic then
    TScriptStatic(C).VclAdjustBounds
  else if C is TScriptEdit then
    TScriptEdit(C).VclAdjustHeight
  else if C is TScriptForm then
    TScriptForm(C).FixVclStyle;   // the lcl sets the style again on BorderStyle
end;

{ behaviour of the vcl lists with an index outside of the list:
  ComboBox  Get empty, Put "List index out of bounds", Delete silent, Insert "Unable to insert a line"
  ListBox   Get "List index ...", Put "Unable to insert a line", Delete silent, Insert "Unable ..."
  Memo      Get empty, Put/Delete/Insert silent
  RadioGroup (TStringList) always "List index out of bounds" }
procedure ListIndexError(Index: Integer);
begin
  raise EStringListError.CreateFmt(SVclListIndexError, [Index]);
end;

procedure InsertLineError;
begin
  raise EStringListError.Create(SVclInsertLineError);
end;

function InList(L: TStrings; Index: Integer): Boolean;
begin
  Result := (Index >= 0) and (Index < L.Count);
end;

procedure CheckListIndex(L: TStrings; Index: Integer);
begin
  if not InList(L, Index) then
    ListIndexError(Index);
end;

function ListGet(C: TControl; L: TStrings; Index: Integer): string;
begin
  Result := '';
  if InList(L, Index) then
    Result := L[Index]
  else if not ((C is TComboBox) or (C is TMemo)) then
    ListIndexError(Index);
end;

procedure ListPut(C: TControl; L: TStrings; Index: Integer; const S: string);
begin
  if InList(L, Index) then
    L[Index] := S
  else if C is TListBox then
    InsertLineError
  else if not (C is TMemo) then
    ListIndexError(Index);
end;

procedure ListDelete(C: TControl; L: TStrings; Index: Integer);
begin
  if InList(L, Index) then
    L.Delete(Index)
  else if C is TScriptRadioGroup then
    ListIndexError(Index);
end;

procedure ListInsert(C: TControl; L: TStrings; Index: Integer; const S: string);
begin
  if Index = -1 then
    L.Add(S)
  else if (Index >= 0) and (Index <= L.Count) then
    L.Insert(Index, S)
  else if C is TScriptRadioGroup then
    ListIndexError(Index)
  else if not (C is TMemo) then
    InsertLineError;
end;

end.
