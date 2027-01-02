(*
  Tiny Hexer - edit control with a calculator button
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit CalcEditWithButton;

{$MODE DELPHI}


interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs,
  StdCtrls, Buttons, ExtCtrls, LCLType, LMessages, THFields, THThemeCore, THFieldCalc,
  THAccessible;

type
  // the lcl does not draw a TSpeedButton inside the native edit window,
  // so the calculator button is a small window of its own
  TCalcButton = class(TCustomControl)
  private
    FDown, FHot: Boolean;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
    procedure CMMouseEnter(var Message: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;
  TGetValueEvent = procedure(Sender: TObject; var Value: string) of object;
  TSetValueEvent = procedure(Sender: TObject; const IValue: int64; var SValue: string) of object;

  TCalcEditWithButton = class(TTHEdit)
  private
    FPrefices: string;
    FAllowByteSuffixes: boolean;
    FNumbersOnly: boolean;
    FOnEnterPress: TNotifyEvent;
    FOnGetValue: TGetValueEvent;
    FOnSetValue: TSetValueEvent;
    FButton: TCalcButton;
    FPopup: TTHFieldCalcPopup;
    FSelectionReplaced: boolean;// to avoid double OnChange if ES_MULTILINE
    function PopupOpen: Boolean;
    procedure ClosePopup;
    procedure SetEditRect;
    procedure CMEnter(var Message: TCMEnter); message CM_ENTER;
    procedure CMExit(var Message: TCMExit); message CM_EXIT;
    function GetValue: int64;
    procedure SetValue(const Value: int64);
    function GetPrefix: char;
    procedure SetPrefix(const Value: char);
    procedure Invalid;
    procedure SetNumbersOnly(const Value: boolean); reintroduce;
    procedure SetPrefices(const Value: string);
    function _CheckRadixToInt64(s: string): int64;
    function _Number2String(i: int64): string;
  protected
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
    procedure aClick(Sender: TObject); virtual;
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure DoOnResize; override;
    function RightMargin: Integer; override;
    procedure KeyPress(var Key: Char); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Change; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function IsValidInput: boolean;
    property Value: int64 read GetValue write SetValue;
  published
    property AllowByteSuffixes: boolean read FAllowByteSuffixes write FAllowByteSuffixes default False;
    property Prefices: string read FPrefices write SetPrefices;
    property NumbersOnly: boolean read FNumbersOnly write SetNumbersOnly default
      True;
    property Prefix: char read GetPrefix write SetPrefix;
    property OnEnterPress: TNotifyEvent read FOnEnterPress write FOnEnterPress;
    property OnGetValue: TGetValueEvent read FOnGetValue write FOnGetValue;
    property OnSetValue: TSetValueEvent read FOnSetValue write FOnSetValue;
    property AutoSelect;
    property AutoSize;
    property Color;
    property DragCursor;
    property DragMode;
    property Enabled;
    property Font;
    property MaxLength;
    property ParentColor;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ReadOnly;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnChange;
    property OnClick;
    property OnDblClick;
    property OnDragDrop;
    property OnDragOver;
    property OnEndDrag;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnKeyPress;
    property OnKeyUp;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnStartDrag;
  end;

implementation
uses
  Themes, THHexEditor, fdlgCalc, uDataConv,SysConst;



resourcestring
  SCalcButton = 'Calculator';

{ TCalcButton }

constructor TCalcButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle - [csSetCaption] + [csNoFocus];
  TabStop := False;
end;

procedure TCalcButton.CMMouseEnter(var Message: TLMessage);
begin
  inherited;
  FHot := True;
  Invalidate;
end;

procedure TCalcButton.CMMouseLeave(var Message: TLMessage);
begin
  inherited;
  FHot := False;
  Invalidate;
end;

procedure TCalcButton.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  // the edit with AutoSize measures its children: the button must not drive the height
  PreferredWidth := 15;
  PreferredHeight := 0;
end;

procedure TCalcButton.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe, AccPress);
end;

procedure TCalcButton.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_PUSHBUTTON;
  Info.Name := UnicodeString(SCalcButton);
  Info.Action := ACC_PRESS;
  if FDown then
    Info.State := STATE_SYSTEM_PRESSED;
end;

procedure TCalcButton.AccPress(Part: Integer);
begin
  Click;
end;

procedure TCalcButton.Paint;
var
  X, Y, i, j: Integer;
begin
  // a one-coloured line icon like the arrow of a combo box
  if FDown then
    Canvas.Brush.Color := THTheme.BtnDown
  else if FHot then
    Canvas.Brush.Color := THTheme.BtnHot
  else
    Canvas.Brush.Color := Parent.Brush.Color;
  Canvas.FillRect(ClientRect);
  X := (Width - 9) div 2;
  Y := (Height - 11) div 2;
  Canvas.Pen.Color := THTheme.Icon;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(X, Y, X + 9, Y + 11);          // the case
  Canvas.Rectangle(X + 2, Y + 2, X + 7, Y + 4);   // the display
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Canvas.Pen.Color;
  for j := 0 to 1 do                              // the keys
    for i := 0 to 1 do
      Canvas.FillRect(Rect(X + 2 + i * 3, Y + 5 + j * 2, X + 4 + i * 3, Y + 6 + j * 2));
  Canvas.Brush.Style := bsSolid;
end;

procedure TCalcButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button = mbLeft then
  begin
    FDown := True;
    Invalidate;
  end;
end;

procedure TCalcButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  // the lcl fires the click itself on mouse up
  FDown := False;
  Invalidate;
  inherited MouseUp(Button, Shift, X, Y);
end;

{ TCalcEditWithButton }

constructor TCalcEditWithButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPrefices := '';
  FNumbersOnly := True;
  FAllowByteSuffixes := False;
  // the form sets the height; the lcl places the button (SetBounds from
  // WM_SIZE loops, because the edit measures its children again)
  AutoSize := False;
  FButton := TCalcButton.Create(Self);
  FButton.Width := 15;
  FButton.Align := alRight;
  if csDesigning in ComponentState then
    FButton.Visible := True
  else FButton.Visible := False;

  FButton.Parent := Self;
  FButton.OnClick := aClick;
  FButton.Cursor := crArrow;
  FSelectionReplaced := False;
  ControlStyle := ControlStyle - [csSetCaption];
end;

destructor TCalcEditWithButton.Destroy;
begin
  try
    FButton.Free;
  except
  end;
  FButton := nil;
  inherited Destroy;
end;


procedure TCalcEditWithButton.GetChildren(Proc: TGetChildProc; Root:
  TComponent);
begin
end;

procedure TCalcEditWithButton.KeyPress(var Key: Char);
var
  ts: string;
  bOK: boolean;
  vTemp: int64;
begin
  if PopupOpen then
  begin
    // while the drop-down is open the field takes an expression; Enter
    // evaluates it
    if Key in [#10, #13] then
    begin
      if FPopup.Apply then
        ClosePopup;
      Key := #0;
    end
    else if Key = #27 then
      Key := #0
    else
      inherited;
    Exit;
  end;
  if Key in [#10,#13] then
  begin
    if Assigned(FOnEnterPress) then
      FOnEnterPress(self);
    inherited;
    Key := #0;
    Exit;
  end;
  if not FNumbersOnly then
    inherited
  else
    case Key of
      #32..#255:
        begin
          // check whether the new text is in the allowed range
          // replace the selected text by the key
          ts := Copy(Text, 1, SelStart) + Key + Copy(Text, SelStart + SelLength
            + 1, MaxInt);
          if ts <> '' then
          begin
            if Pos(ts[1], FPrefices) > 0 then
              Delete(ts, 1, 1);
            bOK := (ts = '') or (ts = 'o') or (ts = '0x') or (ts = '0X') or (ts =
              '$') or (ts = '%');
            if not bOK then
            begin
              bOK := True;
              try
                if FAllowByteSuffixes then
                  bOK := TryParseByteString(ts, vTemp)
                else
                  CheckRadixToInt64(ts);
              except
                bOK := False;
              end;
            end;
            if not bOK then
            begin
              Invalid;
              inherited;
              Key := #0;
              Exit;
            end;
          end;

          FSelectionReplaced := SelLength <> 0;

          inherited;
        end;
    else
      inherited;
    end;
end;

procedure TCalcEditWithButton.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  // no ES_MULTILINE in the lcl edit; the margin is set by EM_SETMARGINS
  Params.Style := Params.Style or WS_CLIPCHILDREN;
end;

procedure TCalcEditWithButton.CreateWnd;
begin
  inherited CreateWnd;
  SetEditRect;
end;

procedure TCalcEditWithButton.SetEditRect;
begin
  if HandleAllocated then
    SendMessage(Handle, EM_SETMARGINS, EC_RIGHTMARGIN, MakeLong(0, RightMargin));
end;

// text ends before the button
function TCalcEditWithButton.RightMargin: Integer;
begin
  Result := 0;
  if FButton <> nil then
    Result := FButton.Width + 2;
end;

procedure TCalcEditWithButton.DoOnResize;
begin
  inherited DoOnResize;
  SetEditRect;
end;


function TCalcEditWithButton.PopupOpen: Boolean;
begin
  Result := (FPopup <> nil) and FPopup.Visible;
end;

procedure TCalcEditWithButton.ClosePopup;
begin
  if FPopup <> nil then
    FPopup.Visible := False;
end;

procedure TCalcEditWithButton.aClick(Sender: TObject);
begin
  if ReadOnly or (not FNumbersOnly) then
    MessageBeep(0)
  else if PopupOpen then
    ClosePopup
  else
  begin
    // the field is the display of the drop-down calculator
    if FPopup = nil then
      FPopup := TTHFieldCalcPopup.CreatePopup(Self, FPrefices);
    FPopup.UpdatePreview;
    if CanFocus then
      SetFocus;
    FPopup.Popup;
  end;
end;

procedure TCalcEditWithButton.Change;
begin
  inherited Change;
  if PopupOpen then
    FPopup.UpdatePreview;
end;

procedure TCalcEditWithButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if PopupOpen and (Key = VK_ESCAPE) then
  begin
    ClosePopup;
    Key := 0;
    Exit;
  end;
  inherited KeyDown(Key, Shift);
end;

procedure TCalcEditWithButton.CMExit(var Message: TCMExit);
begin
  ClosePopup;
  FButton.Visible := False;
  inherited;

end;


procedure TCalcEditWithButton.CMEnter(var Message: TCMEnter);
begin
  FButton.Visible := True;
  if AutoSelect and not (csLButtonDown in ControlState) then
    SelectAll;

  inherited;
end;




function TCalcEditWithButton.GetValue: int64;
var
  s: string;
begin
  if not FNumbersOnly then
    Result := 0
  else
  begin
    if Prefix = #0 then
      s := Text
    else
      s := Copy(Text, 2, MaxInt);
    try
      Result := _CheckRadixToInt64(s);
    except
      Result := 0;
    end;
  end;
end;

procedure TCalcEditWithButton.SetValue(const Value: int64);
begin
  if FNumbersOnly then
  begin
    if Prefix = #0 then
      Text := _Number2String(Value)
    else
      Text := Prefix + _Number2String(Value);
  end
  else
    Invalid;
end;

function TCalcEditWithButton.GetPrefix: char;
begin
  if not FNumbersOnly then
    Result := #0
  else
  begin
    Result := #0;
    if Length(Text) > 0 then
      if Pos(Text[1], FPrefices) > 0 then
        Result := Text[1]
  end;
end;

procedure TCalcEditWithButton.SetPrefix(const Value: char);
begin
  if FNumbersOnly then
  begin
    if Value = #0 then
    begin
      if Prefix <> #0 then
        Text := Copy(Text, 2, MaxInt);
    end
    else
    begin
      if Pos(Value, FPrefices) = 0 then
      begin
        Invalid;
        Exit;
      end;
      if Prefix = #0 then
        Text := Value + Text
      else
        Text := Value + Copy(Text, 2, MaxInt);
    end;
  end
  else
    Invalid;
end;

procedure TCalcEditWithButton.Invalid;
begin
  MessageBeep(MB_ICONERROR);
end;

procedure TCalcEditWithButton.SetNumbersOnly(const Value: boolean);
var
  c: char;
begin
  FNumbersOnly := Value;
  if Value then
  begin
    c := Prefix;
    if c <> #0 then
      if Pos(c, FPrefices) = 0 then
        Prefix := #0;
    self.Value := self.Value;
  end;
end;

procedure TCalcEditWithButton.SetPrefices(const Value: string);
var
  c: char;
begin
  c := Prefix;
  if c <> #0 then
    if Pos(c, Value) = 0 then
      Prefix := #0;
  FPrefices := Value;
end;

function TCalcEditWithButton.IsValidInput: boolean;
var
  S: string;
  N: Int64;
begin
  // KeyPress refuses most of it, but not what is pasted or only begun ('0x')
  S := Text;
  if Prefix <> #0 then
    Delete(S, 1, 1);
  if S = '' then
    Exit(False);
  Result := True;
  if FNumbersOnly then
    if FAllowByteSuffixes then
      Result := TryParseByteString(S, N)
    else
    try
      CheckRadixToInt64(S);
    except
      Result := False;
    end;
end;


function TCalcEditWithButton._CheckRadixToInt64(s: string): int64;
begin
  if Assigned(FOnGetValue) then
    FOnGetValue(self, s);
  if FAllowByteSuffixes then
  begin
    if not TryParseByteString(s, Result) then
       raise EConvertError.CreateFmt(SInvalidInteger, [S]);
  end
  else
    Result := CheckRadixToInt64(s);
end;

function TCalcEditWithButton._Number2String(i: int64): string;
begin
  Result := Number2String(i);
  if Assigned(FOnSetValue) then
    FOnSetValue(Self, i, Result);
end;

end.

