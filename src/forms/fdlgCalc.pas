(*
  Tiny Hexer - dialog: calculator
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgCalc;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, Buttons, StdCtrls, ExtCtrls, Menus, uUtils, uPlugins , LCLType, THDataTypes;

const
  UM_REFRESHMEMORIES = WM_APP + 600;

type
  TLastTyped = (ltNone, ltDigit, ltOpenBrace, ltCloseBrace, ltOperator);

  TdlgCalc = class(TMTHForm)
    btnNum0: TTHButton;
    btnNum6: TTHButton;
    btnNum7: TTHButton;
    btnNum8: TTHButton;
    btnNum9: TTHButton;
    btnNum5: TTHButton;
    btnNum2: TTHButton;
    btnNum1: TTHButton;
    btnNum3: TTHButton;
    btnNum4: TTHButton;
    csbSign: TTHButton;
    csbEq: TTHButton;
    btnNumA: TTHButton;
    btnNumB: TTHButton;
    btnNumC: TTHButton;
    btnNumD: TTHButton;
    btnNumE: TTHButton;
    btnNumF: TTHButton;
    csbInv: TTHButton;
    csbOpenBrace: TTHButton;
    csbCloseBrace: TTHButton;
    csbDiv: TTHButton;
    csbMul: TTHButton;
    csbMinus: TTHButton;
    csbPlus: TTHButton;
    csbAnd: TTHButton;
    csbOr: TTHButton;
    csbXor: TTHButton;
    csbLeft: TTHButton;
    csbRight: TTHButton;
    csbMod: TTHButton;
    btnBack: TTHButton;
    csbCE: TTHButton;
    csbC: TTHButton;
    csbMC: TTHButton;
    csbMR: TTHButton;
    csbMS: TTHButton;
    csbMPlus: TTHButton;
    cbRadix: TTHComboBox;
    cbDataSize: TTHComboBox;
    cbMemory: TTHComboBox;
    Shape1: TShape;
    edDisplay: TLabel;
    lbSign: TLabel;
    PopupMenu1: TPopupMenu;
    Paste1: TMenuItem;
    Copy1: TMenuItem;
    btnCancel: TTHButton;
    btnOK: TTHButton;
    procedure NumberButtonClick(Sender: TObject);
    procedure cbRadixChange(Sender: TObject);
    procedure btnBackClick(Sender: TObject);
    procedure cbDataSizeChange(Sender: TObject);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure csbInvClick(Sender: TObject);
    procedure csbSignClick(Sender: TObject);
    procedure cbMemoryChange(Sender: TObject);
    procedure csbMSClick(Sender: TObject);
    procedure csbMPlusClick(Sender: TObject);
    procedure csbMCClick(Sender: TObject);
    procedure csbMRClick(Sender: TObject);
    procedure csbCEClick(Sender: TObject);
    procedure csbOpenBraceClick(Sender: TObject);
    procedure csbCClick(Sender: TObject);
    procedure csbCloseBraceClick(Sender: TObject);
    procedure csbPlusClick(Sender: TObject);
    procedure csbEqClick(Sender: TObject);
    procedure Paste1Click(Sender: TObject);
    procedure Copy1Click(Sender: TObject);
    procedure Cancel1Click(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure btnOKClick(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
  private
    FCurrentRadix: Byte;
    FLoadValue: int64;
    FDoLoadValue: boolean;
    FFirstDigit: boolean;
    FType: TIntegerType;
    FOpenBraces: Byte;
    FInput: string;
    FLastInput: string;
    FInError: boolean;
    FLastTyped: TLastTyped;
    FHeight: integer;
    procedure EnterDigit(Digit: Char);
    procedure SetControls;
    procedure SelectType(T: TDataType);
    { the value as this type holds it, with its sign }
    function Fit(const Value: int64): int64;
    function CheckStrToValue(s: string; var val: int64): boolean;
    procedure SetDisplayValue(const Value: int64);
    function GetDisplayValue: int64;
    function DigitAllowed(const Digit: Char): boolean;
    procedure CheckClick(btn: TTHButton);
    procedure SetDisplayHint;
    procedure EnterValue(const Value: int64);
    procedure AddCurrentValue;
    procedure InvalidNumber;
    procedure CheckError;
    procedure AddInput(s: string);
    function GetValueText: string;
    procedure SetValueText(const Value: string);
    procedure SetLoadValue(const Value: int64);
    procedure UMRefreshMemories(var Msg: TMessage); message UM_REFRESHMEMORIES;
    procedure Close(Result: integer);
    function GetModalHeight: integer;
  protected
    procedure LoadState; override;
    procedure SaveState; override;
  public
    procedure LoadValues; override;
    procedure SaveValues; override;
    destructor Destroy; override;
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
    property ValueText: string read GetValueText write SetValueText;
    property Value: int64 read GetDisplayValue write SetDisplayValue;
    property LoadValue: int64 write SetLoadValue;
    property ModalHeight: integer read GetModalHeight;
  end;

function fmCalc: TdlgCalc;

implementation

uses uCalcExpr, THHexEditor, uDataConv, uPersistence,
  THClipGate;


{$R *.lfm}

var
  _fm: TdlgCalc = nil;


function fmCalc: TdlgCalc;
begin
  if not Assigned(_fm) then
  try
    _fm := TdlgCalc.Create(Application);
  except
    _fm := nil;
  end;
  Result := _fm;
end;

class function TdlgCalc.IsMade: Boolean;
begin
  Result := Assigned(_fm);
end;

class procedure TdlgCalc.GetWindow(var F: TForm);
begin
  f := fmCalc;
end;

const
  _Radices: array[0..3] of Byte = (16,10,8,2);


procedure TdlgCalc.EnterDigit(Digit: Char);
var
  s: string;
  i: int64;
begin
  CheckError;
  if FLastTyped = ltCloseBrace then
    Beep
  else
  begin
    Digit := Upcase(Digit);
    if not DigitAllowed(Digit) then
    begin
      Beep;
      Exit;
    end;
    s := edDisplay.Caption;
    if FFirstDigit then
    begin
      FFirstDigit := False;
      s := '';
    end;
    if s = '0' then
      s := '';
    s := s+Digit;
    if CheckStrToValue(s,i) then
    begin
      edDisplay.Caption := s;
      SetDisplayHint;
      FLastTyped := ltDigit;
    end
    else
      Beep;
  end;
end;

procedure TdlgCalc.NumberButtonClick(Sender: TObject);
begin
  CheckError;
  EnterDigit(TTHButton(Sender).Caption[1]);
end;

type
  TMemory = record
    IsSet: boolean;
    Value: int64;
  end;

var
  _Memories: array[0..7] of TMemory;


procedure TdlgCalc.SetControls;
const
  DisableDigits: array[0..3] of Byte = (
    // hex: all digits
    0,
    // dec: not those with bit 1 in Tag
    1,
    // oct: not those with bit 2
    2,
    // bin: not those with bit 4
    4
  );
var
  i, j: integer;
begin
  j := DisableDigits[cbRadix.ItemIndex];
  for i := 0 to Pred(ComponentCount) do
    if Components[i] is TTHButton then
      with TTHButton(Components[i]) do
        if (Tag and 16) = 16 then
        begin
          Enabled := (j = 0) or ((Tag and j) <> j);
        end;
  csbMC.Enabled := _Memories[cbMemory.ItemIndex].IsSet;
  csbMR.Enabled := _Memories[cbMemory.ItemIndex].IsSet;
  csbMPlus.Enabled := _Memories[cbMemory.ItemIndex].IsSet;
  csbCloseBrace.Enabled := FOpenBraces > 0;
  csbOpenBrace.Enabled := FOpenBraces < 128;
  csbEq.Enabled := FOpenBraces = 0;
end;

procedure TdlgCalc.cbRadixChange(Sender: TObject);
var
  NewRadix: Byte;
  i: int64;
begin
  try
    CheckError;
  except
    FCurrentRadix := _Radices[cbRadix.ItemIndex];
    raise;
  end;
  NewRadix := _Radices[cbRadix.ItemIndex];
  if NewRadix <> FCurrentRadix then
  try
    FFirstDigit := True;
    i := GetDisplayValue;
    FCurrentRadix := NewRadix;
    SetDisplayValue(i);
  finally
    FCurrentRadix := NewRadix;
  end;
  SetControls;
end;

procedure TdlgCalc.btnBackClick(Sender: TObject);
var
  s:string;
begin
  CheckError;
  s := edDisplay.Caption;
  if FFirstDigit then
  begin
    edDisplay.Caption := '0';
    FFirstDigit := False;
  end
  else
  begin
    if s = '0' then
      Beep
    else
    begin
      Delete(s,Length(s),1);
      if (s = '') or (s = '-') then
        s := '0';
      edDisplay.Caption := s;
      SetDisplayHint;
    end;
  end;
end;

function TdlgCalc.CheckStrToValue(s: string; var val: int64): boolean;
begin
  Result := AToU64(s, FCurrentRadix, val);
  if Result then
    if FCurrentRadix = 10 then
      // from 2^63 on AToU64 returns the bits
      Result := (Fit(val) = val) and (not FType.Signed or ((val < 0) = (s[1] = '-')))
    else
      // the bits
      Result := (FType.Size = 8) or (val shr (FType.Size * 8) = 0);
end;

function TdlgCalc.Fit(const Value: int64): int64;
var
  B: TDataBytes;
begin
  FType.SetInt(Value, B);
  Result := FType.AsInt(B);
end;

procedure TdlgCalc.SelectType(T: TDataType);
begin
  if T is TIntegerType then
    cbDataSize.ItemIndex := cbDataSize.Items.IndexOfObject(T);
end;

procedure TdlgCalc.cbDataSizeChange(Sender: TObject);
var
  NewType: TIntegerType;
  i: int64;
begin
  NewType := TIntegerType(cbDataSize.Items.Objects[cbDataSize.ItemIndex]);
  try
    CheckError;
  except
    FType := NewType;
    raise;
  end;
  if NewType <> FType then
  try
    i := GetDisplayValue;
    FType := NewType;
    SetDisplayValue(i);
  finally
    FType := NewType;
  end;
  SetControls;
end;

procedure TdlgCalc.SetDisplayValue(const Value: int64);
var
  B: TDataBytes;
  Bits: int64;
begin
  FFirstDigit := True;
  FType.SetInt(Value, B);
  if FCurrentRadix = 10 then
    edDisplay.Caption := FType.ToText(B, dbDec)
  else
  begin
    Bits := 0;
    Move(B, Bits, FType.Size);
    edDisplay.Caption := IntToRadixLen64(Bits, FCurrentRadix, 0);
  end;
  SetDisplayHint;
end;

procedure TdlgCalc.FormKeyPress(Sender: TObject; var Key: Char);
begin
  case Key of
    '0'..'9','a'..'f','A'..'F': begin if btnok.Visible and btnok.Enabled then btnOK.SetFocus; EnterDigit(UpCase(Key)); end;
    #8: CheckClick(btnBack);
    '(': CheckClick(csbOpenBrace);
    ')': CheckClick(csbCloseBrace);
    '+': CheckClick(csbPlus);
    '-': CheckClick(csbMinus);
    '*': CheckClick(csbMul);
    '/': CheckClick(csbDiv);
    '<': CheckClick(csbLeft);
    '>': CheckClick(csbRight);
    '=',#13,#10: CheckClick(csbEQ);
    ^C: SetClipText(ValueText);
    ^V: ValueText := ClipText;
    #27:
    begin
      Close(mrCancel);
    end;
  end;
  Key := #0;
end;

function TdlgCalc.DigitAllowed(const Digit: Char): boolean;
begin
  Result := False;
  case FCurrentRadix of
    16: Result := Digit in ['0'..'9','a'..'f','A'..'F'];
    10: Result := Digit in ['0'..'9'];
     8: Result := Digit in ['0'..'7'];
     2: Result := Digit in ['0'..'1'];
  end;
end;

// the shown value counts as typed: the next operator takes it
procedure TdlgCalc.EnterValue(const Value: int64);
begin
  if FLastTyped = ltCloseBrace then
    Beep
  else
  begin
    SetDisplayValue(Value);
    FLastTyped := ltDigit;
  end;
end;

procedure TdlgCalc.csbInvClick(Sender: TObject);
begin
  CheckError;
  EnterValue(GetDisplayValue xor $ffffffffffffffff);
end;

procedure TdlgCalc.csbSignClick(Sender: TObject);
var
  i: int64;
begin
  CheckError;
  i := GetDisplayValue;
  TrySubtractU64(0, i, i);
  EnterValue(i);
end;

procedure TdlgCalc.cbMemoryChange(Sender: TObject);
begin
  CheckError;
  SetControls;
end;

procedure LoadMemories;
var
  i: integer;
  j: integer;
begin
  for i := 0 to 7 do
    with _Memories[i] do
    begin
      j := LoadConfigInt(nil,'S'+IntToStr(i), 0, 'dlgCalc');
      IsSet := j <> 0;
      if IsSet then
        Value := LoadConfigInt(nil,'M'+IntToStr(i), 0, 'dlgCalc');
    end;
end;

var
  _Init: boolean = False;

procedure CheckInitMemories;
begin
  if not _Init then
  try
    FillChar(_Memories, sizeof(_Memories),#0);
    LoadMemories;
  finally
    _Init := True;
  end;
end;

procedure SaveMemories;
var
  i: integer;
begin
  for i := 0 to 7 do
    with _Memories[i] do
    begin
      if IsSet then
        SaveConfigInt(nil,'S'+IntToStr(i), 1, 'dlgCalc')
      else
        SaveConfigInt(nil,'S'+IntToStr(i), 0, 'dlgCalc');
      SaveConfigInt(nil,'M'+IntToStr(i), Value, 'dlgCalc');
    end;
  for i := 0 to Pred(Screen.FormCount) do
    if (Screen.Forms[i] is TdlgCalc) then
        Screen.Forms[i].Perform(UM_REFRESHMEMORIES, 0, 0)
end;

procedure TdlgCalc.csbMSClick(Sender: TObject);
begin
  CheckError;
  with _Memories[cbMemory.ItemIndex] do
  begin
    Value := GetDisplayValue;
    IsSet := True;
  end;
  SaveMemories;
  SetControls;
end;

procedure TdlgCalc.csbMPlusClick(Sender: TObject);
var
  i: int64;
begin
  CheckError;
  with _Memories[cbMemory.ItemIndex] do
  begin
    i := GetDisplayValue;
    TryAddU64(i, Value, Value);
    IsSet := True;
  end;
  SaveMemories;
  SetControls;
end;

procedure TdlgCalc.csbMCClick(Sender: TObject);
begin
  with _Memories[cbMemory.ItemIndex] do
  begin
    IsSet := False;
    Value := 0;
  end;
  SaveMemories;
  SetControls;
end;

procedure TdlgCalc.csbMRClick(Sender: TObject);
begin
  CheckError;
  EnterValue(_Memories[cbMemory.ItemIndex].Value);
end;

procedure TdlgCalc.CheckClick(btn: TTHButton);
begin
  if btn.Enabled then
    btn.Click
  else
    Beep;
end;

function TdlgCalc.GetDisplayValue: int64;
begin
  if not AToU64(edDisplay.Caption, FCurrentRadix, Result) then
    InvalidNumber;
  Result := Fit(Result);
end;

procedure TdlgCalc.SetDisplayHint;
begin
  lbSign.Font.Style := [];
  lbSign.Caption := '(-)';
  lbSign.Visible := FType.Signed and (GetDisplayValue < 0) and (Copy(edDisplay.Caption,1,1) <> '-')
end;

procedure TdlgCalc.csbCEClick(Sender: TObject);
begin
  CheckError;
  if FLastTyped = ltCloseBrace then
    Beep
  else
  begin
    edDisplay.Caption := '0';
    SetDisplayHint;
    if FLastTyped <> ltNone then
      FLastTyped := ltDigit;
  end;
end;

procedure TdlgCalc.csbOpenBraceClick(Sender: TObject);
begin
  CheckError;
  if FLastTyped = ltDigit then
    Beep
  else
  begin
    Inc(FOpenBraces);
    AddInput('(');
    FFirstDigit := True;
    FLastTyped := ltOpenBrace;
    SetControls;
  end;
end;

procedure TdlgCalc.csbCClick(Sender: TObject);
begin
  FOpenBraces := 0;
  FInput := '';
  FLastInput := '';
  FInError := False;
  lbSign.Visible := False;
  FLastTyped := ltNone;
  CheckClick(csbCE);
  SetControls;
end;

procedure TdlgCalc.csbCloseBraceClick(Sender: TObject);
begin
  CheckError;
  if FLastTyped in [ltNone, ltOperator] then
    Beep
  else
  begin
    AddCurrentValue;
    Dec(FOpenBraces);
    AddInput(')');
    FFirstDigit := True;
    FLastTyped := ltCloseBrace;
    SetControls;
  end;
end;

procedure TdlgCalc.csbPlusClick(Sender: TObject);
begin
  CheckError;
  if FLastTyped = ltOpenBrace then
    Beep
  else
  begin
    if FLastTyped = ltOperator then
      FInput := FLastInput
    else
      if FLastTyped <> ltCloseBrace then
        AddCurrentValue;
    with TTHButton(Sender) do
      AddInput(Caption);
    FFirstDigit := True;
    FLastTyped := ltOperator;
  end;
end;

procedure TdlgCalc.AddCurrentValue;
begin
  AddInput('0X'+IntToRadixLen64(GetDisplayValue, 16, 0));
  FLastTyped := ltDigit;
end;

procedure TdlgCalc.InvalidNumber;
begin
  with lbSign do
  begin
    Caption := 'E';
    Font.Style := [fsBold];
    Visible := True;
    FInError := True;
    CheckError;
  end;
end;

procedure TdlgCalc.CheckError;
begin
  if FInError then
  begin
    Beep;
    Abort;
  end;
end;

procedure TdlgCalc.csbEqClick(Sender: TObject);
begin
  CheckError;
  if FLastTyped in [ltOperator,ltDigit,ltNone] then
    AddCurrentValue;

  try
    SetDisplayValue(CalcInteger(FInput, (FType.Size = 8) and not FType.Signed));
  except
    InvalidNumber;
  end;

  FOpenBraces := 0;
  FInput := '';
  FLastInput := '';
  FInError := False;
  FLastTyped := ltDigit;
  FFirstDigit := True;
  SetControls;
end;

procedure TdlgCalc.AddInput(s: string);
begin
  FLastInput := FInput;
  FInput := FInput+' '+s+' ';
end;

function TdlgCalc.GetValueText: string;
begin
  try
    CheckError;
    Result := edDisplay.Caption;
  except
    Result := '';
  end;
end;

procedure TdlgCalc.SetValueText(const Value: string);
var
  i: integer;
  c: Char;
  V: int64;
begin
  if FType.Signed and (FCurrentRadix = 10) and (Copy(Trim(Value), 1, 1) = '-') then
  begin
    CheckError;
    if CheckStrToValue(Trim(Value), V) then
      EnterValue(V)
    else
      Beep;
    Exit;
  end;
  FFirstDigit := True;
  for i := 1 to Length(Value) do
    if Value[i] in ['a'..'f','A'..'F','0'..'9'] then
    begin
      c := Value[i];
      KeyPress(c);
    end;
end;

procedure TdlgCalc.Paste1Click(Sender: TObject);
begin
  ValueText := ClipText;
end;

procedure TdlgCalc.Copy1Click(Sender: TObject);
begin
  SetClipText(ValueText);
end;

procedure TdlgCalc.Cancel1Click(Sender: TObject);
begin
  Close(mrCancel);
end;

procedure TdlgCalc.FormShow(Sender: TObject);
begin
  FCurrentRadix := _Radices[cbRadix.ItemIndex];
  FType := TIntegerType(cbDataSize.Items.Objects[cbDataSize.ItemIndex]);
  FFirstDigit := True;
  FInput := '';
  FLastInput := '';
  FInError := False;
  FLastTyped := ltNone;

  FOpenBraces := 0;
  SetControls;

  if FDoLoadValue then
  begin
    FDoLoadValue := False;
    Value := FLoadValue;
  end;
end;

procedure TdlgCalc.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  SaveMemories;
end;


procedure TdlgCalc.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to DataTypeCount - 1 do
    if DataTypes(i) is TIntegerType then
      cbDataSize.Items.AddObject(DataTypes(i).Name, DataTypes(i));
  SelectType(FindDataType('u32'));
  FType := TIntegerType(cbDataSize.Items.Objects[cbDataSize.ItemIndex]);
  // the client height with the OK/Cancel row; the tool window hides the row
  FHeight := ClientHeight;
  FDoLoadValue := False;
  HelpKeyWord := '';
  FCurrentRadix := 16;
  cbRadix.ItemIndex := 0;
  CheckInitMemories;
end;

destructor TdlgCalc.Destroy;
begin
  if _fm = Self then
    _fm := nil;
  inherited;
end;

procedure TdlgCalc.SetLoadValue(const Value: int64);
begin
  FDoLoadValue := True;
  FLoadValue := Value;
end;

procedure TdlgCalc.LoadState;
begin
  if not (fsModal in FormState) then
  begin
    inherited; // the placement only when floating, see TMTHForm.KeepsState
    btnOK.Visible := False;
    btnCancel.Visible := False;
    ClientHeight := csbPlus.Top + csbPlus.Height + 8;   // the keys, without the OK row
    LoadValues;
  end
  else
  begin
    ClientHeight := btnOK.Top + btnOK.Height + 8;
    btnOK.Enabled := True;
    btnCancel.Enabled := True;
    case Number_Format of
      nfDec: cbRadix.ItemIndex := 1;
      nfOct: cbRadix.ItemIndex := 2;
      nfHex, nfNone: cbRadix.ItemIndex := 0;
    end;
    SelectType(FindDataType('s64'));
    cbDataSizeChange(cbDataSize);
    cbRadixChange(cbRadix);
  end;
end;

procedure TdlgCalc.SaveState;
begin
  if not (fsModal in FormState) then
  begin
    inherited; // the placement only when floating, see TMTHForm.KeepsState
    SaveValues;
  end;
end;

const
  // the name of the form, a second one would have another
  SECTION = 'dlgCalc';

procedure TdlgCalc.LoadValues;
var
  i: Integer;
begin
  i := LoadOptionInt(SECTION, 'Radix', cbRadix.ItemIndex);
  if (i <> cbRadix.ItemIndex) and (i >= 0) and (i < cbRadix.Items.Count) then
  begin
    cbRadix.ItemIndex := i;
    cbRadixChange(cbRadix);
  end;
  SelectType(FindDataType(LoadConfigString(nil, 'Type', '', SECTION)));
  cbDataSizeChange(cbDataSize);
end;

procedure TdlgCalc.SaveValues;
begin
  SaveOptionInt(SECTION, 'Radix', cbRadix.ItemIndex);
  SaveConfigString(nil, 'Type', FType.Id, SECTION);
end;

{ only the tool window; fmCalc would make it for a calculator of its own
  (the modal one of the number fields) }
procedure TdlgCalc.FormActivate(Sender: TObject);
begin
  if self = _fm then
  begin
    NotifyLink(lnFormShown, self);
    NotifyLink(lnNonModalActivated, self);
  end;
end;

procedure TdlgCalc.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    CheckClick(csbC)
  end;
end;

procedure TdlgCalc.UMRefreshMemories(var Msg: TMessage);
begin
  if not (csDestroying in ComponentState) then
  begin
    csbMC.Enabled := _Memories[cbMemory.ItemIndex].IsSet;
    csbMR.Enabled := _Memories[cbMemory.ItemIndex].IsSet;
    csbMPlus.Enabled := _Memories[cbMemory.ItemIndex].IsSet;
  end;
end;


procedure TdlgCalc.Close(Result: integer);
begin
  if fsModal in FormState then
    ModalResult := Result
  else
    inherited Close;
end;

function TdlgCalc.GetModalHeight: integer;
begin
  Result := btnOK.Top + btnOK.Height + 8 + (Height - ClientHeight);
end;

procedure TdlgCalc.btnOKClick(Sender: TObject);
begin
  CheckClick(csbEq);
  Close(mrOk);
end;

end.
