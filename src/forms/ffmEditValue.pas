(*
  Tiny Hexer - tool window: value editor
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit ffmEditValue;

{$MODE DELPHI}

interface

uses
  THDataTypes,
  THButtons, THFields, THThemeCore, uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls,
  Forms, THHexEditorEx,
  Dialogs, StdCtrls, uUtils, Menus, Buttons, ExtCtrls, uExpression, uScript,
  ActnList, uMacro, clipbrd;

type
  // the lcl does not publish OnContextPopup of TScrollBox
  TScrollBox = class(Forms.TScrollBox)
  published
    property OnContextPopup;
  end;
  TfmEditValue = class(TMTHForm)
    Label1: TLabel;
    cbDataType: TTHComboBox;
    cbBigEndian: TCheckBox;
    Label2: TLabel;
    btnApply: TTHButton;
    Label3: TLabel;
    ScrollBox1: TScrollBox;
    Label4: TLabel;
    cbBase: TTHComboBox;
    pbBits: TPaintBox;
    btnPlus1: TTHButton;
    btnPlus: TTHButton;
    btnMinus1: TTHButton;
    btnMinus: TTHButton;
    btnFind: TTHButton;
    PopupMenu1: TPopupMenu;
    Clearcurrentbyte1: TMenuItem;
    Clearallbytes1: TMenuItem;
    N2: TMenuItem;
    Switchcurrentbyte1: TMenuItem;
    Switchallbytes1: TMenuItem;
    btnHelp_1: TTHButton;
    ActionList1: TActionList;
    acEditValueSearch: TAction;
    EditPopup: TPopupMenu;
    Undo1: TMenuItem;
    N1: TMenuItem;
    Cut1: TMenuItem;
    Copy1: TMenuItem;
    Paste1: TMenuItem;
    Delete1: TMenuItem;
    N3: TMenuItem;
    SelectAll1: TMenuItem;
    CopyasHex1: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure edValueChange(Sender: TObject);
    procedure edValueKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure cbDataTypeClick(Sender: TObject);
    procedure cbBaseClick(Sender: TObject);
    procedure cbBigEndianClick(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure btnMinusClick(Sender: TObject);
    procedure btnPlusClick(Sender: TObject);
    procedure btnMinus1Click(Sender: TObject);
    procedure btnPlus1Click(Sender: TObject);
    procedure pbBitsPaint(Sender: TObject);
    procedure pbBitsMouseMove(Sender: TObject; Shift: TShiftState; X,
      Y: Integer);
    procedure pbBitsClick(Sender: TObject);
    procedure btnApplyClick(Sender: TObject);
    procedure ScrollBox1ContextPopup(Sender: TObject; MousePos: TPoint;
      var Handled: Boolean);
    procedure Switchcurrentbyte1Click(Sender: TObject);
    procedure PopupMenu1Popup(Sender: TObject);
    procedure Clearcurrentbyte1Click(Sender: TObject);
    procedure Switchallbytes1Click(Sender: TObject);
    procedure Clearallbytes1Click(Sender: TObject);
    procedure btnHelp_1Click(Sender: TObject);
    procedure acEditValueSearchUpdate(Sender: TObject);
    procedure acEditValueSearchExecute(Sender: TObject);
    procedure EditPopupPopup(Sender: TObject);
    procedure Undo1Click(Sender: TObject);
    procedure Cut1Click(Sender: TObject);
    procedure Copy1Click(Sender: TObject);
    procedure Paste1Click(Sender: TObject);
    procedure Delete1Click(Sender: TObject);
    procedure SelectAll1Click(Sender: TObject);
    procedure CopyasHex1Click(Sender: TObject);
  private
{$IFDEF TESTCORE}
  public // tests/orig reach the helpers of the form
{$ENDIF}
    FFirst: Boolean;
    FPopupPos: TPoint;
    FDataPos: int64;
    FWWidth: integer;
    FLastEditor: Pointer;
    FSwapped: boolean;
    edValue: TTHEdit; // the lcl edit (utf-8)
    FValueError: Boolean; // the value is shown in the error font
    FType: TDataType; // nil: nothing to show
    FBytes: TDataBytes; // the value, little endian
    procedure UpdateControls;
    function GetData: boolean;
    procedure ShowData;
    function GetDataText: string;
    function SetDataText(SIn: string): Boolean;
    procedure SwapBytes;
    function GetDataLength: byte;
    procedure ErrorFont;
    procedure NormFont;
    function IsMouseOverBit(const X, Y: integer; var Byte, Bit: integer):
      Boolean;
    function GetCopyData: string;
    procedure SetEditorPos(const Pos: Int64);
    function EditorSelStart: Int64;
    procedure CheckEnablebtnApply;
  protected
    procedure SaveState; override;
    procedure LoadState; override;
    procedure ThemeChanged; override;
  public
    procedure LoadValues; override;
    procedure SaveValues; override;
    procedure UpdateData(const Forced: Boolean);
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
    property DataLength: byte read GetDataLength;
    property DataPos: int64 read FDataPos;
    procedure Loaded; override;
  end;

function fmEditValue: TfmEditValue;
function fmEditValueVisible: boolean;

implementation

uses THHexEditor, uStrings, ffmChild, fdlgFindReplace,
  uPersistence, Math, THGdi, THDrawUtils, uCmdSpec, uCmdActions;

{$R *.lfm}

var
  _fm: TfmEditValue = nil;

function fmEditValue: TfmEditValue;
begin
  if not Assigned(_fm) then
  try
    _fm := TfmEditValue.Create(Application);
  except
    _fm := nil;
  end;
  Result := _fm;
end;

function fmEditValueVisible: boolean;
begin
  Result := Assigned(_fm) and _fm.Visible;
end;

class function TfmEditValue.IsMade: Boolean;
begin
  Result := Assigned(_fm);
end;

class procedure TfmEditValue.GetWindow(var F: TForm);
begin
  f := fmEditValue;
end;

const
  _Power2: array[0..7] of Byte = (1, 2, 4, 8, 16, 32, 64, 128);

procedure TfmEditValue.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to DataTypeCount - 1 do
    cbDataType.Items.AddObject(DataTypes(i).Name, DataTypes(i));
  CmdMissingActions(ActionList1, 'EditValue');
  ActionList1.Images := _MainImageList;
  btnFind.Action := acEditValueSearch;
  edValue :=
TTHEdit.Create(self);
  with edValue do
  begin
    Parent := self;
    Left := cbDataType.Left;
    Top := 36;
    Width := cbDataType.Width;
    Height := 23;
    TabOrder := 2;
    OnChange := edValueChange;
    OnKeyDown := edValueKeyDown;
    PopupMenu := EditPopup;
    AutoSelect := True;
  end;
  ActiveControl := edValue;
  FFirst := True;
  FDataPos := 0;
  FWWidth := 18;
end;

procedure TfmEditValue.FormDestroy(Sender: TObject);
begin
  if _fm = Self then
    _fm := nil;
  edValue.Free;
end;

procedure TfmEditValue.FormShow(Sender: TObject);
begin
  if FFirst then
  try
    UpdateData(True);
  finally
    FFirst := False;
  end;
end;

function TfmEditValue.GetData: boolean;
begin
  Result := HasCurrentHChild;
  if Result then
    with CurrentHChild do
    try
      FDataPos := Min(Editor.SelStart, Editor.SelEnd);
      if (Editor.DataSize - FDataPos) < DataLength then
        Result := False
      else
      begin
        Editor.ReadBuffer(FBytes, FDataPos, DataLength)
      end;
    except
      Result := False;
    end;
end;

procedure TfmEditValue.ShowData;
begin
  try
    Label4.Enabled := FType.HasBase;
    cbBase.Enabled := Label4.Enabled;
    // a guid needs the place of the radix
    Label4.Visible := Label4.Enabled;
    cbBase.Visible := Label4.Enabled;
    if cbBase.Visible then
      edValue.Width := cbDataType.Width
    else
      edValue.Width := cbBase.Left + cbBase.Width - edValue.Left;

    Label2.Enabled := True;
    Label3.Enabled := True;
    edValue.Enabled := True;
    edValue.OnChange := nil;
    try
      edValue.Text := GetDataText;
    finally
      edValue.OnChange := edValueChange;
    end;
    // runs on every move of the cursor: the selection only for typing, and
    // the bits with the next paint instead of at once
    if edValue.Focused then
      edValue.SelectAll;
    btnApply.Enabled := False;
    ScrollBox1.Enabled := True;
    pbBits.Enabled := True;
    pbBits.Width := (FWWidth * DataLength * 8) + 4;
    pbBits.Invalidate;
    if Screen.ActiveForm = self then
      NotifyLink(lnRepaintEditor, self);
  except
    UpdateControls;
  end;
end;

procedure TfmEditValue.UpdateControls;
begin
  if not (csDestroying in ComponentState) then
  begin
    edValue.Text := '';
    btnApply.Enabled := False;
    Label2.Enabled := False;
    Label4.Enabled := False;
    Label3.Enabled := False;
    edValue.Enabled := False;
    cbBase.Enabled := False;
    ScrollBox1.Enabled := False;
    pbBits.Width := 0;
    pbBits.Enabled := False;
    pbBits.Repaint;
    NormFont;
  end;
end;

procedure TfmEditValue.UpdateData(const Forced: Boolean);
begin
  if csDestroying in ComponentState then Exit;
  if Forced or (not HasCurrentHChild) or (FLastEditor <> CurrentHEditor) or (FDataPos <>
    Min(CurrentHEditor.SelStart, CurrentHEditor.SelEnd)) then
  begin
    if HasCurrentHChild then
      FLastEditor := CurrentHEditor
    else
      FLastEditor := nil;

    if FLastEditor = nil then
      UpdateControls
    else
    begin
      pbBits.Enabled := True;
      NormFont;
      if cbDataType.ItemIndex < 0 then
        FType := nil
      else
        FType := TDataType(cbDataType.Items.Objects[cbDataType.ItemIndex]);
      if (FType = nil) or (not GetData) then
        UpdateControls
      else
      begin
        if cbBigEndian.Checked then
          SwapBytes;
        ShowData;
      end;
    end;
  end;
end;

procedure TfmEditValue.edValueChange(Sender: TObject);
begin
  if not edValue.Enabled then
    NormFont
  else
  begin
    if not SetDataText(edValue.Text) then
    begin
      ErrorFont;
      btnApply.Enabled := False;
    end
    else
    begin
      NormFont;
      CheckEnablebtnApply;
      pbBits.Repaint;
    end;
  end;
end;

function TfmEditValue.GetDataText: string;
begin
  try
    Result := FType.ToText(FBytes, TDataBase(cbBase.ItemIndex));
    NormFont;
  except
    on E: EDataValue do
    begin
      Result := E.Message;
      ErrorFont;
    end;
  end;
end;

function TfmEditValue.SetDataText(SIn: string): Boolean;
var
  o: TScript;
begin
  Result := True;
  try
    if (Length(sIn) > 1) and (sIn[1] = '=') then
    begin
      if FType.ScriptType = '' then
        Exit(False);
      o := TScript.Create;
      with o do
      try
        SetScriptEvents(o);
        LoadFromString('var a ' + FType.ScriptType + ':a ' + sIn, 'ValueEditor');
        Run;
        if FType is TIntegerType then
          TIntegerType(FType).SetInt(OrdinalVarValue(LastAssignment), FBytes)
        else if FType is TFloatType then
          TFloatType(FType).SetFloat(FloatVarValue(LastAssignment), FBytes)
        else if not (FType is TCharType) then
          Result := False
        else if IsOrdinalVar(LastAssignment) then
          TCharType(FType).SetInt(OrdinalVarValue(LastAssignment), FBytes)
        else
          TCharType(FType).SetChar(TextVarValue(LastAssignment), FBytes);
      finally
        Free;
      end;
    end
    else
      FType.FromText(sIn, TDataBase(cbBase.ItemIndex), FBytes);
  except
    Result := False;
  end;
end;

procedure TfmEditValue.cbDataTypeClick(Sender: TObject);
begin
  UpdateData(True);
end;

procedure TfmEditValue.cbBaseClick(Sender: TObject);
var
  CanApply: Boolean;
begin
  // the same value, a changed one is still not written
  CanApply := btnApply.Enabled;
  ShowData;
  btnApply.Enabled := CanApply and edValue.Enabled;
end;

procedure TfmEditValue.cbBigEndianClick(Sender: TObject);
begin
  UpdateData(True);
end;

procedure TfmEditValue.SwapBytes;
begin
  FSwapped := True;
  if DataLength > 0 then
    FType.ChangeOrder(FBytes);
end;

function TfmEditValue.GetDataLength: byte;
begin
  if not pbBits.Enabled or (FType = nil) then
    Result := 0
  else
    Result := FType.Size;
end;

procedure TfmEditValue.FormActivate(Sender: TObject);
begin
  NotifyLink(lnRepaintEditor, self);
  NotifyLink(lnNonModalActivated, self);
  if edValue.CanFocus then
    edValue.SetFocus;
end;

procedure TfmEditValue.btnMinusClick(Sender: TObject);
begin
  // at the end, where there are not enough bytes, DataLength is 0
  if FType <> nil then
    SetEditorPos(EditorSelStart - FType.Size);
  UpdateData(True);
end;

procedure TfmEditValue.btnPlusClick(Sender: TObject);
begin
  SetEditorPos(EditorSelStart + DataLength);
  UpdateData(True);
end;

procedure TfmEditValue.btnMinus1Click(Sender: TObject);
begin
  SetEditorPos(EditorSelStart - 1);
  UpdateData(True);
end;

procedure TfmEditValue.btnPlus1Click(Sender: TObject);
begin
  SetEditorPos(EditorSelStart + 1);
  UpdateData(True);
end;

procedure TfmEditValue.ErrorFont;
begin
  FValueError := True;
  with edValue.Font do
  begin
    Style := [fsBold];
    Color := THTheme.ErrorText;
  end;
end;

procedure TfmEditValue.NormFont;
begin
  with edValue.Font do
  begin
    Style := [];
    Color := clWindowText;
  end;
  FValueError := False;
end;

{ a switch of the design sets the font colour of the value back to its first
  one: the error font again, in the colour of the new design }
procedure TfmEditValue.ThemeChanged;
begin
  inherited ThemeChanged;
  if FValueError then
    ErrorFont
  else
    NormFont;
end;

procedure TfmEditValue.pbBitsPaint(Sender: TObject);
var
  i,
    l,
    p,
    x,
    bi: integer;
  r: TRect;
  s: string;

begin
  with pbBits.Canvas do
  begin
    Brush.Color := THTheme.Surface;
    Brush.Style := bsSolid;
    FillRect(pbBits.ClientRect);
    if not pbBits.Enabled then
      Exit;
    x := 0;
    for i := 0 to Pred(DataLength) do
    begin
      for bi := 0 to 7 do
      begin
        p := (FWWidth * (bi + (8 * i))) + (FWWidth div 3);
        r := Rect(p, 2, p + (FWWidth * 2 div 3), 2 + (FWWidth * 2 div 3));
        DrawCheckBox(pbBits.Canvas, r, (FBytes[i] and _Power2[7 - bi]) <> 0);
        Brush.Style := bsClear;
        Font.Color := THTheme.Text;
        l := ((r.Right - r.Left - TextWidth('w')) div 2) + r.Left;
        TextOut(l, r.Bottom + 1, IntToStr(7 - bi));
        if bi = 0 then
          x := l;
      end;
      if i <> Pred(DataLength) then
      begin
        Pen.Color := THTheme.Line;
        MoveTo(r.Right + (FWWidth div 6), 0);
        LineTo(r.Right + (FWWidth div 6), pbBits.Height);
      end;
      s := 'Byte ' + IntToStr(i);
      Font.Color := THTheme.TextSecondary;
      TextOut(x, r.Bottom + 2 + TextHeight(s), s);
    end;
  end;
end;

procedure TfmEditValue.pbBitsMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  iByte, iBit: integer;
begin
  if IsMouseOverBit(X, Y, iByte, iBit) then
  begin
    pbBits.Hint := Format(STR_VE_HINT_BITS, [iByte, iBit, _Power2[iBit]]);
    pbBits.ShowHint := True;
    pbBits.Cursor := crHandPoint
  end
  else
  begin
    pbBits.Hint := '';
    pbBits.ShowHint := False;
    pbBits.Cursor := crDefault;
  end;
end;

function TfmEditValue.IsMouseOverBit(const X, Y: integer; var Byte,
  Bit: integer): Boolean;
var
  i: integer;
begin
  Result := False;
  Byte := -1;
  i := 2 + (FWWidth * 2 div 3);
  Byte := (X div FWWidth) div 8;
  if Y in [2..i] then
  begin
    i := X mod FWWidth;
    Result := i in [FWWidth div 3..(FWWidth div 3) + (FWWidth * 2 div 3)];
    if Result then
      Bit := 7 - ((X div FWWidth) mod 8);
  end;
end;

procedure TfmEditValue.pbBitsClick(Sender: TObject);
var
  p: TPoint;

  iBit,
    iByte: integer;
begin
  GetCursorPos(p);
  p := pbBits.ScreenToClient(p);
  if IsMouseOverBit(p.X, p.Y, iByte, iBit) then
  begin
    FBytes[iByte] := FBytes[iByte] xor _Power2[iBit];
    ShowData;
    CheckEnablebtnApply;
  end;
end;

procedure TfmEditValue.btnApplyClick(Sender: TObject);
var
  Pos: Int64;
  b: TBytes;
begin
  if cbBigEndian.Checked then
    SwapBytes;
  try
    FSwapped := False;
    if HasCurrentHChild then
    begin
      SetLength(b, DataLength);
      Move(FBytes, b[0], DataLength);
      // updating the window for the new data would move DataPos
      Pos := DataPos;
      CurrentHChild.ReplaceBytes(Pos, b);
      NotifyLink(lnFocusEditor, self);
      SetEditorPos(Pos);
    end;
  finally
    if cbBigEndian.Checked and not FSwapped then
      SwapBytes;
    SetFocus;
  end;
end;

function TfmEditValue.GetCopyData: string;
var
  i: integer;
begin
  Result := '';
  if cbBigEndian.Checked then
    SwapBytes;
  try
    for i := 0 to Pred(DataLength) do
      Result := Result+Char(FBytes[i]);
  finally
    if cbBigEndian.Checked then
      SwapBytes;
  end;
end;


procedure TfmEditValue.SaveState;
begin
  inherited;
  SaveValues;
end;

procedure TfmEditValue.LoadState;
begin
  inherited;
  LoadValues;
end;

const
  // the name of the form, a second one would have another
  SECTION = 'fmEditValue';

procedure TfmEditValue.SaveValues;
begin
  if cbDataType.ItemIndex >= 0 then
    SaveConfigString(nil, 'Type', TDataType(cbDataType.Items.Objects[cbDataType.ItemIndex]).Id, SECTION);
  SaveOptionInt(SECTION, 'BE', Ord(cbBigEndian.Checked));
  SaveOptionInt(SECTION, 'Base', cbBase.ItemIndex);
end;

procedure TfmEditValue.LoadValues;
begin
  // an unknown type gives the first one
  cbDataType.ItemIndex := Max(cbDataType.Items.IndexOfObject(FindDataType(LoadConfigString(nil,
    'Type', '', SECTION))), 0);
  cbBase.ItemIndex := EnsureRange(LoadOptionInt(SECTION, 'Base', 2), 0, cbBase.Items.Count - 1);
  cbBigEndian.Checked := LoadOptionInt(SECTION, 'BE', 0) <> 0;
  // the first time FormShow does it
  if not FFirst then
    UpdateData(True);
end;

procedure TfmEditValue.ScrollBox1ContextPopup(Sender: TObject;
  MousePos: TPoint; var Handled: Boolean);
begin
  FPopupPos := MousePos;
end;

procedure TfmEditValue.Switchcurrentbyte1Click(Sender: TObject);
var
  iByte, iBit: Integer;
begin
  IsMouseOverBit(FPopupPos.X, FPopupPos.Y, iByte, iBit);
  if iByte in [0..GetDataLength - 1] then
  begin
    FBytes[iByte] := FBytes[iByte] xor 255;
    ShowData;
    CheckEnablebtnApply;
  end;
end;

procedure TfmEditValue.PopupMenu1Popup(Sender: TObject);
begin
  SwitchAllBytes1.Enabled := GetDataLength > 1;
  Clearallbytes1.Enabled := GetDataLength > 1;
end;

procedure TfmEditValue.Clearcurrentbyte1Click(Sender: TObject);
var
  iByte, iBit: Integer;
begin
  IsMouseOverBit(FPopupPos.X, FPopupPos.Y, iByte, iBit);
  if iByte in [0..GetDataLength - 1] then
  begin
    FBytes[iByte] := 0;
    ShowData;
    CheckEnablebtnApply;
  end;
end;

procedure TfmEditValue.Switchallbytes1Click(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to GetDataLength - 1 do
    FBytes[i] := FBytes[i] xor 255;
  ShowData;
  CheckEnablebtnApply;
end;

procedure TfmEditValue.Clearallbytes1Click(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to GetDataLength - 1 do
    FBytes[i] := 0;
  ShowData;
  CheckEnablebtnApply;
end;

procedure TfmEditValue.btnHelp_1Click(Sender: TObject);
begin
  Help_Jump(self.ClassName)
end;


function TfmEditValue.EditorSelStart: Int64;
begin
  if HasCurrentHChild then
    Result := Min(CurrentHEditor.SelStart, CurrentHEditor.SelEnd)
  else
    Result := -1;
end;

procedure TfmEditValue.SetEditorPos(const Pos: Int64);
begin
  if HasCurrentHChild then
    CurrentHEditor.Seek(Pos, SoFromBeginning);
end;

procedure TfmEditValue.CheckEnablebtnApply;
begin
  btnApply.Enabled := HasCurrentHChild and (not CurrentHEditor.ReadOnlyView);
end;

procedure TfmEditValue.acEditValueSearchUpdate(Sender: TObject);
begin
  acEditValueSearch.Enabled := DataLength > 0;
end;

procedure TfmEditValue.acEditValueSearchExecute(Sender: TObject);
begin
  with dlgFindReplace do
  begin
    Visible := True;
    BringToFront;
    NoReplace;
    DataToFind := GetCopyData;
  end;
end;

procedure TfmEditValue.edValueKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key in [VK_UP, VK_DOWN, VK_RETURN]) and ((Shift = [ssShift]) or (Shift =[])) then
  begin
    try
      if btnApply.Enabled then
        btnApply.Click;
      if (Key = VK_DOWN) then
      begin
        if Shift = [] then
        begin
          if btnPlus.Enabled then
            btnPlus.Click
          else
            if btnPlus1.Enabled then
              btnPlus1.Click;
        end
        else
        begin
          if btnPlus1.Enabled then
            btnPlus1.Click;
        end;
      end
      else
      if Key = VK_UP then
      begin
        if Shift = [] then
        begin
          if btnMinus.Enabled then
            btnMinus.Click
          else
            if btnMinus1.Enabled then
              btnMinus1.Click
        end
        else
        begin
          if btnMinus1.Enabled then
            btnMinus1.Click
        end;
      end;
    finally
      Key := 0;
    end;
  end;
end;

procedure TfmEditValue.Loaded;
begin
  inherited;
  NoMacros(ActionList1);
end;


procedure TfmEditValue.EditPopupPopup(Sender: TObject);
begin
  Undo1.Enabled := edValue.CanUndo;
  Cut1.Enabled := (edValue.SelLength <> 0) and (not edValue.ReadOnly);
  Copy1.Enabled := edValue.SelLength <> 0;
  CopyAsHex1.Enabled := DataLength > 0;
  Paste1.Enabled := (Clipboard.HasFormat(CF_TEXT));
  Delete1.Enabled := (edValue.SelLength <> 0)  and (not edValue.ReadOnly);
  SelectAll1.Enabled := edValue.Text <> edValue.SelText;
end;

procedure TfmEditValue.Undo1Click(Sender: TObject);
begin
  edValue.Undo;
end;

procedure TfmEditValue.Cut1Click(Sender: TObject);
begin
  edValue.CutToClipboard;
end;

procedure TfmEditValue.Copy1Click(Sender: TObject);
begin
  edValue.CopyToClipboard
end;

procedure TfmEditValue.Paste1Click(Sender: TObject);
begin
  edValue.PasteFromClipboard
end;

procedure TfmEditValue.Delete1Click(Sender: TObject);
begin
  edValue.Perform(WM_CLEAR, 0, 0)
end;

procedure TfmEditValue.SelectAll1Click(Sender: TObject);
begin
  edValue.SelectAll;
end;

procedure TfmEditValue.CopyasHex1Click(Sender: TObject);
var
  str: string;
begin
  str := GetCopyData;
  THSetHexClipboardData(PChar(str), Length(str), 'Hex Data', True, False);
end;

initialization
  // the commands for scripts
  CmdAddWindow('EditValue', 'EditValueSearch', 'edit',
    'Searches for the current value.', 'read-editor, ui');

end.


