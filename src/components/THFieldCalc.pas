(*
  Tiny Hexer - the drop-down calculator of a calculator field
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

(* The field itself is the display: the drop-down never takes the focus, its
  keys type into the field, and the field may hold an expression such as
  0x100+0x20*2 while the drop-down is open. Above the keys the result is shown
  in hex and decimal; Enter or "=" puts it into the field. *)

unit THFieldCalc;

{$MODE DELPHI}

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls,
  LCLType, LMessages, StrUtils, THThemeCore, THAccessible;

const
  UM_CLOSEPOPUP = WM_APP + 610;

type
  { gives the values of the active editor; set by the main window }
  TFieldCalcValues = function(var APos, ASelStart, ASelEnd, ASize: Int64): Boolean;

  TFieldKeyKind = (fkDigit, fkOperator, fkValue, fkAction, fkAccent);

  TFieldKey = record
    Caption: string;
    Insert: string;     // text typed into the field; '' for an action
    Kind: TFieldKeyKind;
    R: TRect;
  end;

  TFieldKeyEvent = procedure(Sender: TObject; Index: Integer) of object;

  { all keys in one control: a click never moves the focus }
  TTHKeyGrid = class(TCustomControl)
  private
    FHot, FDown: Integer;
    FOnKey: TFieldKeyEvent;
    procedure CMMouseLeave(var Message: TLMessage); message CM_MOUSELEAVE;
    function KeyAt(X, Y: Integer): Integer;
    procedure AccDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure AccPress(Part: Integer);
    function AccCount: Integer;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    Keys: array of TFieldKey;
    constructor Create(AOwner: TComponent); override;
    procedure AddKey(const ACaption, AInsert: string; AKind: TFieldKeyKind; X, Y, W, H: Integer);
    procedure InvalidateKey(Index: Integer);
    property OnKey: TFieldKeyEvent read FOnKey write FOnKey;
  end;

  { the drop-down: a hint window, because that is shown without activation }
  TTHFieldCalcPopup = class(THintWindow)
  private
    FEdit: TCustomEdit;
    FPrefices: string;
    FHex: Boolean;
    FPreview, FPreview2: TLabel;
    FGrid: TTHKeyGrid;
    FHexKey, FDecKey: Integer;
    procedure KeyClick(Sender: TObject; Index: Integer);
    procedure InsertText(const S: string);
    procedure InsertValue(const S: string);
    function FormatValue(V: Int64): string;
    procedure WMMouseActivate(var Message: TLMessage); message WM_MOUSEACTIVATE;
    procedure UMClosePopup(var Message: TLMessage); message UM_CLOSEPOPUP;
  protected
    procedure Paint; override;
    procedure VisibleChanged; override;
  public
    constructor CreatePopup(AEdit: TCustomEdit; const APrefices: string);
    { shows it under the field }
    procedure Popup;
    { the field's text changed: show the result again }
    procedure UpdatePreview;
    { evaluates the field and writes the result into it; false if invalid }
    function Apply: Boolean;
  end;

var
  FieldCalcValues: TFieldCalcValues = nil;

{ evaluates an integer expression: numbers as in the fields (0x1F, $1F, 1Fh,
  o17, %101, 31), + - * / mod and or xor not shl shr << >> and parentheses }
function EvalFieldExpr(const S: string; out V: Int64): Boolean;

implementation

uses
  THCallbacks,
  THHexEditor, uDataConv;

{ the expression evaluator: a small recursive descent parser }

type
  TExprParser = record
    S: string;
    P: Integer;
    Ok: Boolean;
  end;

procedure SkipBlanks(var E: TExprParser);
begin
  while (E.P <= Length(E.S)) and (E.S[E.P] in [' ', #9]) do
    Inc(E.P);
end;

function PeekWord(var E: TExprParser): string;
var
  Q: Integer;
begin
  SkipBlanks(E);
  Q := E.P;
  while (Q <= Length(E.S)) and (E.S[Q] in ['a'..'z', 'A'..'Z']) do
    Inc(Q);
  Result := LowerCase(Copy(E.S, E.P, Q - E.P));
end;

function TakeOp(var E: TExprParser; const Op: string): Boolean;
begin
  SkipBlanks(E);
  if Op[1] in ['a'..'z'] then
    Result := PeekWord(E) = Op
  else
    Result := Copy(E.S, E.P, Length(Op)) = Op;
  if Result then
    Inc(E.P, Length(Op));
end;

function ParseOr(var E: TExprParser): Int64; forward;

function ParsePrimary(var E: TExprParser): Int64;
var
  Q: Integer;
  T: string;
begin
  Result := 0;
  SkipBlanks(E);
  if E.P > Length(E.S) then
  begin
    E.Ok := False;
    Exit;
  end;
  if TakeOp(E, '(') then
  begin
    Result := ParseOr(E);
    if not TakeOp(E, ')') then
      E.Ok := False;
    Exit;
  end;
  if TakeOp(E, '-') then
    Exit(-ParsePrimary(E));
  if TakeOp(E, '+') then
    Exit(ParsePrimary(E));
  if TakeOp(E, '~') or TakeOp(E, 'not') then
    Exit(not ParsePrimary(E));
  // a number: letters and digits as far as they go, plus the radix marks
  Q := E.P;
  if E.S[Q] in ['$', '%'] then
    Inc(Q);
  while (Q <= Length(E.S)) and (E.S[Q] in ['0'..'9', 'a'..'z', 'A'..'Z']) do
    Inc(Q);
  if (Q <= Length(E.S)) and (E.S[Q] = '%') then
    Inc(Q);
  T := Copy(E.S, E.P, Q - E.P);
  if T = '' then
  begin
    E.Ok := False;
    Exit;
  end;
  try
    Result := CheckRadixToInt64(T);
    E.P := Q;
  except
    E.Ok := False;
  end;
end;

// the processor cannot divide the smallest number by -1
function CanDivide(const A, B: Int64): Boolean;
begin
  Result := (B <> 0) and ((B <> -1) or (A <> Low(Int64)));
end;

function ParseMul(var E: TExprParser): Int64;
var
  R: Int64;
begin
  Result := ParsePrimary(E);
  while E.Ok do
    if TakeOp(E, '*') then
      Result := Result * ParsePrimary(E)
    else if TakeOp(E, '/') or TakeOp(E, 'div') then
    begin
      R := ParsePrimary(E);
      if CanDivide(Result, R) then Result := Result div R else E.Ok := False;
    end
    else if TakeOp(E, 'mod') then
    begin
      R := ParsePrimary(E);
      if CanDivide(Result, R) then Result := Result mod R else E.Ok := False;
    end
    else if TakeOp(E, '<<') or TakeOp(E, 'shl') then
      Result := Result shl ParsePrimary(E)
    else if TakeOp(E, '>>') or TakeOp(E, 'shr') then
      Result := Result shr ParsePrimary(E)
    else if TakeOp(E, 'and') then
      Result := Result and ParsePrimary(E)
    else
      Break;
end;

function ParseAdd(var E: TExprParser): Int64;
begin
  Result := ParseMul(E);
  while E.Ok do
    if TakeOp(E, '+') then
      Result := Result + ParseMul(E)
    else if TakeOp(E, '-') then
      Result := Result - ParseMul(E)
    else
      Break;
end;

function ParseOr(var E: TExprParser): Int64;
begin
  Result := ParseAdd(E);
  while E.Ok do
    if TakeOp(E, 'or') then
      Result := Result or ParseAdd(E)
    else if TakeOp(E, 'xor') then
      Result := Result xor ParseAdd(E)
    else
      Break;
end;

function EvalFieldExpr(const S: string; out V: Int64): Boolean;
var
  E: TExprParser;
begin
  E.S := S;
  E.P := 1;
  E.Ok := Trim(S) <> '';
  V := 0;
  if E.Ok then
    V := ParseOr(E);
  SkipBlanks(E);
  Result := E.Ok and (E.P > Length(E.S));
end;

{ TTHKeyGrid }

constructor TTHKeyGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHot := -1;
  FDown := -1;
  TabStop := False;
end;

procedure TTHKeyGrid.AddKey(const ACaption, AInsert: string; AKind: TFieldKeyKind;
  X, Y, W, H: Integer);
var
  i: Integer;
begin
  i := Length(Keys);
  SetLength(Keys, i + 1);
  Keys[i].Caption := ACaption;
  Keys[i].Insert := AInsert;
  Keys[i].Kind := AKind;
  Keys[i].R := Rect(X, Y, X + W, Y + H);
end;

function TTHKeyGrid.KeyAt(X, Y: Integer): Integer;
var
  i: Integer;
begin
  for i := 0 to High(Keys) do
    if PtInRect(Keys[i].R, Point(X, Y)) then
      Exit(i);
  Result := -1;
end;

procedure TTHKeyGrid.CreateWnd;
begin
  inherited CreateWnd;
  MakeAccessible(Self, AccDescribe, AccPress, AccCount);
end;

function TTHKeyGrid.AccCount: Integer;
begin
  Result := Length(Keys);
end;

procedure TTHKeyGrid.AccDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  if Part = 0 then
  begin
    Info.Role := ROLE_SYSTEM_GROUPING;
    Exit;
  end;
  Info.Role := ROLE_SYSTEM_PUSHBUTTON;
  Info.Name := UnicodeString(Keys[Part - 1].Caption);
  Info.Action := ACC_PRESS;
  Info.Bounds := Keys[Part - 1].R;
  // the key held down, or the chosen radix
  if (Part - 1 = FDown) or
    ((Keys[Part - 1].Kind = fkAction) and (Keys[Part - 1].Insert = '*')) then
    Info.State := STATE_SYSTEM_PRESSED;
end;

procedure TTHKeyGrid.AccPress(Part: Integer);
begin
  if (Part > 0) and Assigned(FOnKey) then
    FOnKey(Self, Part - 1);
end;

procedure TTHKeyGrid.InvalidateKey(Index: Integer);
begin
  Invalidate;
end;

procedure TTHKeyGrid.CMMouseLeave(var Message: TLMessage);
begin
  inherited;
  FHot := -1;
  Invalidate;
end;

procedure TTHKeyGrid.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  k: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  k := KeyAt(X, Y);
  if k <> FHot then
  begin
    FHot := k;
    Invalidate;
  end;
end;

procedure TTHKeyGrid.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button = mbLeft then
  begin
    FDown := KeyAt(X, Y);
    Invalidate;
  end;
end;

procedure TTHKeyGrid.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  k: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  k := KeyAt(X, Y);
  if (Button = mbLeft) and (k >= 0) and (k = FDown) and Assigned(FOnKey) then
    FOnKey(Self, k);
  FDown := -1;
  Invalidate;
end;

procedure TTHKeyGrid.Paint;
var
  i: Integer;
  R: TRect;
  Fill, Border, Txt: TColor;
  TS: TTextStyle;
begin
  Canvas.Brush.Color := THTheme.Surface;
  Canvas.FillRect(ClientRect);
  TS := Canvas.TextStyle;
  TS.Alignment := taCenter;
  TS.Layout := tlCenter;
  TS.SingleLine := True;
  TS.ShowPrefix := False;
  TS.Opaque := False;
  for i := 0 to High(Keys) do
  begin
    R := Keys[i].R;
    InflateRect(R, -1, -1);
    case Keys[i].Kind of
      fkDigit:
        begin
          Fill := THTheme.BtnFill; Border := THTheme.BtnBorder;
        end;
      fkAccent:
        begin
          Fill := THTheme.AccFill; Border := Fill;
        end;
      fkValue, fkAction:
        begin
          Fill := THTheme.Surface; Border := Fill;
        end;
    else
      Fill := THTheme.SubFill; Border := Fill;
    end;
    if Keys[i].Kind = fkAccent then
    begin
      if i = FDown then Fill := THTheme.AccDown
      else if i = FHot then Fill := THTheme.AccHot;
      Border := Fill;
      Txt := THTheme.AccText;
    end
    else
    begin
      if i = FDown then
      begin
        Fill := THTheme.BtnDown; if Border <> THTheme.BtnBorder then Border := Fill;
      end
      else if i = FHot then
      begin
        Fill := THTheme.BtnHot; if Border <> THTheme.BtnBorder then Border := Fill;
      end;
      Txt := THTheme.Text;
    end;
    // the selected radix is marked like a pressed toggle
    if (Keys[i].Kind = fkAction) and (Keys[i].Insert = '*') then
    begin
      Fill := THTheme.SubDown; Border := Fill;
    end;
    Canvas.Brush.Color := Fill;
    Canvas.Pen.Color := Border;
    Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 6, 6);
    Canvas.Font.Assign(Font);
    if Keys[i].Kind = fkDigit then
      Canvas.Font.Name := 'Segoe UI Semibold';
    Canvas.Font.Color := Txt;
    Canvas.TextRect(R, R.Left, R.Top, Keys[i].Caption, TS);
  end;
end;

{ TTHFieldCalcPopup }

const
  KW = 34;      // key width
  KH = 28;      // key height
  GAP = 8;      // between the blocks
  PAD = 8;

constructor TTHFieldCalcPopup.CreatePopup(AEdit: TCustomEdit; const APrefices: string);

  procedure Row(Y: Integer; const Caps: array of string; X: Integer;
    Kind: TFieldKeyKind; const Ins: array of string);
  var
    i: Integer;
  begin
    for i := 0 to High(Caps) do
      FGrid.AddKey(Caps[i], Ins[i], Kind, X + i * KW, Y, KW, KH);
  end;

var
  X2, X3, Y, W: Integer;
begin
  inherited Create(AEdit);
  FEdit := AEdit;
  FPrefices := APrefices;
  FHex := Number_Format <> nfDec;
  AutoHide := False;
  Color := THTheme.Surface;
  Font.Name := 'Segoe UI';
  Font.Height := -12;
  Font.Color := THTheme.Text;

  FPreview := TLabel.Create(Self);
  FPreview.Parent := Self;
  FPreview.AutoSize := False;
  FPreview.Font.Name := 'Consolas';
  FPreview.Font.Height := -14;
  FPreview.Layout := tlCenter;
  FPreview.Transparent := True;
  // the result in the other radix, smaller, on a line of its own
  FPreview2 := TLabel.Create(Self);
  FPreview2.Parent := Self;
  FPreview2.AutoSize := False;
  FPreview2.Font.Name := 'Consolas';
  FPreview2.Font.Height := -12;
  FPreview2.Font.Color := THTheme.TextSecondary;
  FPreview2.Layout := tlCenter;
  FPreview2.Transparent := True;

  FGrid := TTHKeyGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.Font.Assign(Font);
  FGrid.OnKey := KeyClick;

  W := 7 * KW + 2 * GAP;
  FPreview.SetBounds(PAD + 4, PAD, W - 4, 20);
  FPreview2.SetBounds(PAD + 4, PAD + 20, W - 4, 16);
  Y := 0;
  // the editor's values, typed into the field as numbers
  FGrid.AddKey('Position', '#pos', fkValue, 0, Y, 2 * KW, 24);
  FGrid.AddKey('Sel. start', '#ss', fkValue, 2 * KW, Y, 2 * KW, 24);
  FGrid.AddKey('Sel. end', '#se', fkValue, 4 * KW, Y, 2 * KW, 24);
  FGrid.AddKey('Size', '#size', fkValue, 6 * KW, Y, KW + 2 * GAP, 24);
  Y := 28;
  X2 := 4 * KW + GAP;
  X3 := X2 + 2 * KW + GAP;
  Row(Y, ['C', 'D', 'E', 'F'], 0, fkDigit, ['C', 'D', 'E', 'F']);
  Row(Y + KH, ['8', '9', 'A', 'B'], 0, fkDigit, ['8', '9', 'A', 'B']);
  Row(Y + 2 * KH, ['4', '5', '6', '7'], 0, fkDigit, ['4', '5', '6', '7']);
  Row(Y + 3 * KH, ['0', '1', '2', '3'], 0, fkDigit, ['0', '1', '2', '3']);
  Row(Y, ['(', ')'], X2, fkOperator, ['(', ')']);
  Row(Y + KH, ['<<', '>>'], X2, fkOperator, ['<<', '>>']);
  Row(Y + 2 * KH, ['and', 'or'], X2, fkOperator, [' and ', ' or ']);
  Row(Y + 3 * KH, ['xor', 'mod'], X2, fkOperator, [' xor ', ' mod ']);
  Row(Y, ['/'], X3, fkOperator, ['/']);
  Row(Y + KH, ['*'], X3, fkOperator, ['*']);
  Row(Y + 2 * KH, ['-'], X3, fkOperator, ['-']);
  Row(Y + 3 * KH, ['+'], X3, fkOperator, ['+']);
  Y := Y + 4 * KH + 4;
  FHexKey := Length(FGrid.Keys);
  FGrid.AddKey('Hex', '', fkAction, 0, Y, KW + 6, KH);
  FDecKey := Length(FGrid.Keys);
  FGrid.AddKey('Dec', '', fkAction, KW + 6, Y, KW + 6, KH);
  FGrid.AddKey('Back', '', fkAction, 2 * KW + 12, Y, 2 * KW - 12, KH);
  FGrid.AddKey('Clear', '', fkAction, X2, Y, 2 * KW, KH);
  FGrid.AddKey('=', '', fkAccent, X3, Y, KW + 0, KH);
  FGrid.SetBounds(PAD, PAD + 42, W, Y + KH);
  SetBounds(0, 0, W + 2 * PAD, PAD + 42 + Y + KH + PAD);
  if FHex then
    FGrid.Keys[FHexKey].Insert := '*'
  else
    FGrid.Keys[FDecKey].Insert := '*';
  UpdatePreview;
end;

procedure TTHFieldCalcPopup.WMMouseActivate(var Message: TLMessage);
begin
  // a click on the keys must leave the focus in the field
  Message.Result := MA_NOACTIVATE;
end;

type
  TMSLLHookStruct = record
    pt: Windows.TPoint;
    mouseData, flags, time: DWORD;
    dwExtraInfo: ULONG_PTR;
  end;
  PMSLLHookStruct = ^TMSLLHookStruct;

const
  WH_MOUSE_LL = 14;

var
  OpenPopup: TTHFieldCalcPopup = nil;
  PopupHook: HHOOK = 0;

{ a click beside the drop-down and beside its field closes it }
function PopupMouseHook(nCode: Integer; wP: WPARAM; lP: LPARAM): LRESULT; stdcall;
var
  R: Windows.TRect;
  Pt: Windows.TPoint;
begin
  try
    if (nCode = HC_ACTION) and (OpenPopup <> nil) and OpenPopup.HandleAllocated then
      case wP of
        WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN,
        WM_NCLBUTTONDOWN, WM_NCRBUTTONDOWN:
          begin
            Pt := PMSLLHookStruct(lP)^.pt;
            Windows.GetWindowRect(OpenPopup.Handle, R);
            if not Windows.PtInRect(R, Pt) then
            begin
              Windows.GetWindowRect(OpenPopup.FEdit.Handle, R);
              if not Windows.PtInRect(R, Pt) then
                PostMessage(OpenPopup.Handle, UM_CLOSEPOPUP, 0, 0);
            end;
          end;
      end;
    Result := CallNextHookEx(PopupHook, nCode, wP, lP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure TTHFieldCalcPopup.UMClosePopup(var Message: TLMessage);
begin
  Visible := False;
end;

procedure TTHFieldCalcPopup.VisibleChanged;
begin
  inherited VisibleChanged;
  if Visible then
  begin
    OpenPopup := Self;
    if PopupHook = 0 then
      PopupHook := SetWindowsHookEx(WH_MOUSE_LL, @PopupMouseHook, HInstance, 0);
  end
  else if OpenPopup = Self then
  begin
    OpenPopup := nil;
    if PopupHook <> 0 then
      UnhookWindowsHookEx(PopupHook);
    PopupHook := 0;
  end;
end;

procedure TTHFieldCalcPopup.Paint;
begin
  Canvas.Brush.Color := THTheme.Surface;
  Canvas.Pen.Color := THTheme.BtnBorder;
  Canvas.Rectangle(ClientRect);
end;

function TTHFieldCalcPopup.FormatValue(V: Int64): string;
begin
  // no octal here: hex unless the program shows decimal
  if FHex then
    Result := Offset2String(nfHex, V)
  else
    Result := Offset2String(nfDec, V);
end;

procedure TTHFieldCalcPopup.Popup;
var
  Pt: TPoint;
  L, T: Integer;
  WA: TRect;
begin
  Pt := FEdit.ClientToScreen(Point(0, FEdit.Height));
  WA := Screen.MonitorFromPoint(Pt).WorkareaRect;
  L := Pt.X - 2;
  T := Pt.Y;
  if L + Width > WA.Right then
    L := WA.Right - Width;
  if T + Height > WA.Bottom then
    T := FEdit.ClientToScreen(Point(0, 0)).Y - Height - 2;
  Left := L;
  Top := T;
  // like a calculator: the first key replaces what is in the field
  FEdit.SelectAll;
  Visible := True;
end;

procedure TTHFieldCalcPopup.UpdatePreview;
var
  S: string;
  V: Int64;
begin
  S := FEdit.Text;
  if (S <> '') and (Pos(S[1], FPrefices) > 0) then
    Delete(S, 1, 1);
  if EvalFieldExpr(S, V) then
  begin
    FPreview.Font.Color := THTheme.Text;
    FPreview.Caption := '= ' + FormatValue(V);
    if FHex then
      FPreview2.Caption := '  ' + IntToStr(V)
    else
      FPreview2.Caption := '  0x' + IntToHex(V, 0);
  end
  else
  begin
    FPreview.Font.Color := THTheme.TextSecondary;
    FPreview2.Caption := '';
    if Trim(S) = '' then
      FPreview.Caption := ''
    else
      FPreview.Caption := '= ?';
  end;
end;

function TTHFieldCalcPopup.Apply: Boolean;
var
  S, Pre: string;
  V: Int64;
begin
  S := FEdit.Text;
  Pre := '';
  if (S <> '') and (Pos(S[1], FPrefices) > 0) then
  begin
    Pre := S[1];
    Delete(S, 1, 1);
  end;
  Result := EvalFieldExpr(S, V);
  if Result then
  begin
    // a negative result in a field with a "-" prefix becomes "-" and the amount
    if (V < 0) and (Pre = '') and (Pos('-', FPrefices) > 0) then
    begin
      Pre := '-';
      V := -V;
    end;
    FEdit.Text := Pre + FormatValue(V);
    FEdit.SelStart := Length(FEdit.Text);
  end
  else
    Beep;
end;

procedure TTHFieldCalcPopup.InsertText(const S: string);
begin
  FEdit.SelText := S;
end;

procedure TTHFieldCalcPopup.InsertValue(const S: string);
const
  NUM = ['0'..'9', 'a'..'z', 'A'..'Z', '$', '%'];
var
  T: string;
  A, B: Integer;
begin
  // a value replaces the number at the caret instead of being glued to it
  if FEdit.SelLength = 0 then
  begin
    T := FEdit.Text;
    A := FEdit.SelStart;        // characters before the caret
    B := A;
    while (A > 0) and (T[A] in NUM) do
      Dec(A);
    while (B < Length(T)) and (T[B + 1] in NUM) do
      Inc(B);
    // a leading relative sign of the field stays
    if (A = 0) and (B > 0) and (Pos(T[1], FPrefices) > 0) then
      A := 1;
    FEdit.SelStart := A;
    FEdit.SelLength := B - A;
  end;
  FEdit.SelText := S;
end;

procedure TTHFieldCalcPopup.KeyClick(Sender: TObject; Index: Integer);
var
  K: TFieldKey;
  P, SS, SE, Sz: Int64;
  C: string;
begin
  K := FGrid.Keys[Index];
  if K.Kind = fkAccent then
  begin
    Apply;
    Exit;
  end;
  if K.Kind = fkValue then
  begin
    if Assigned(FieldCalcValues) and FieldCalcValues(P, SS, SE, Sz) then
    begin
      if K.Insert = '#pos' then InsertValue(FormatValue(P))
      else if K.Insert = '#ss' then InsertValue(FormatValue(SS))
      else if K.Insert = '#se' then InsertValue(FormatValue(SE))
      else InsertValue(FormatValue(Sz));
    end
    else
      Beep;
    Exit;
  end;
  if (Index = FHexKey) or (Index = FDecKey) then
  begin
    FHex := Index = FHexKey;
    FGrid.Keys[FHexKey].Insert := IfThen(FHex, '*', '');
    FGrid.Keys[FDecKey].Insert := IfThen(FHex, '', '*');
    FGrid.Invalidate;
    UpdatePreview;
    Exit;
  end;
  if K.Kind = fkAction then
  begin
    if K.Caption = 'Clear' then
      FEdit.Text := ''
    else if (FEdit.SelLength = 0) and (FEdit.SelStart > 0) then
    begin
      // back: delete the character before the caret
      P := FEdit.SelStart;
      C := FEdit.Text;
      Delete(C, P, 1);
      FEdit.Text := C;
      FEdit.SelStart := P - 1;
    end
    else
      FEdit.SelText := '';
    Exit;
  end;
  // a digit in hex mode starts a number with 0x
  if (K.Kind = fkDigit) and FHex then
  begin
    C := Copy(FEdit.Text, 1, FEdit.SelStart);
    if (C = '') or not (C[Length(C)] in ['0'..'9', 'a'..'z', 'A'..'Z']) then
      InsertText('0x' + K.Insert)
    else
      InsertText(K.Insert);
  end
  else
    InsertText(K.Insert);
end;

end.
