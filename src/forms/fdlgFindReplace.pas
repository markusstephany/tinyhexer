(*
  Tiny Hexer - dialog: find and replace
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgFindReplace;

{$MODE DELPHI}

interface

uses
  uMTHForm, SysUtils, Windows, Messages, Classes, Graphics, Controls,
  StdCtrls, Forms, Buttons, ExtCtrls, THButtons, THFields, THDataTypes, uUtils, THHexEditor, THCharsets, clipbrd, THHexEditorEx, LMessages;

type
  // copied bytes of an editor are pasted as hex values
  TTHComboBox = class(THFields.TTHComboBox)
  protected
    // the lcl has no EditWndProc; the paste of the edit part reaches WndProc
    procedure WndProc(var Message: TLMessage); override;
  end;

  // search record
  TFindReplaceRec = record
    StrTextToFind, // textual format
      StrTextToReplace,
      StrDataToFind, // real data to find
      StrDataToReplace: string; // real data to replace with
    StrWildcard: string;
    BoolIgnoreCase, // ignore upper/lower case
      BoolUseWildcard,
      BoolWildcardIsChar, // stands for a character of a text, not for a byte
      BoolFindText,
      BoolRegExp, // regular expression
      BoolReplaceText, // find/replace by text or hex data
      BoolReplaceAll,
      BoolBackwards,
      BoolInSelection, // only in the selected range
      BoolWrap: Boolean; // on at the other end
    // nil: as in the editor
    FindCharset, ReplaceCharset: TTHCharset;
    // the last match: 0 editor, 1 SelStart, 2 SelCount, 3 no valid match
    ResFlags: array[0..5] of Int64;
  end;

  TFindButtonClick = procedure(Sender: TObject; var bCanReplace: boolean) of
    object;

  TdlgFindReplace = class(TMTHForm)
    Label1: TLabel;
    cbFindText: TCheckBox;
    cbNoCase: TCheckBox;
    Label2: TLabel;
    cbReplace: TTHComboBox;
    cbReplaceText: TCheckBox;
    cbFind: TTHComboBox;
    btnClose: TTHButton;
    btnReplaceAll: TTHButton;
    btnReplace: TTHButton;
    cbUseWildcard: TCheckBox;
    cbWildcardIsChar: TCheckBox;
    cbBackwards: TCheckBox;
    cbInSelection: TCheckBox;
    cbWrap: TCheckBox;
    edWildcard: TTHEdit;
    btnHelp_NoH: TTHButton;
    btnFind: TTHButton;
    btnReplaceShow: TTHButton;
    cbRegExp: TCheckBox;
    cbModeFind: TTHComboBox;
    cbModeReplace: TTHComboBox;
    Label3: TLabel;
    Label4: TLabel;
    pnModeFind: TPanel;
    pnModeReplace: TPanel;
    cbTypeFind: TTHComboBox;
    cbTypeReplace: TTHComboBox;
    cbBigEndian: TCheckBox;
    pnFind: TPanel;
    pnReplace: TPanel;
    pnFooter: TTHFooter;
    procedure cbFindChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure btnReplaceAllClick(Sender: TObject);
    procedure cbFindClick(Sender: TObject);
    procedure cbReplaceClick(Sender: TObject);
    procedure btnHelp_NoHClick(Sender: TObject);
    procedure btnReplaceShowClick(Sender: TObject);
    procedure btnFindClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure btnReplaceClick(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure cbReplaceEnter(Sender: TObject);
    procedure cbReplaceExit(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure cbRegExpClick(Sender: TObject);
    procedure cbFindTextClick(Sender: TObject);
    procedure cbReplaceTextClick(Sender: TObject);
    procedure cbModeFindChange(Sender: TObject);
    procedure cbReplaceChange(Sender: TObject);
    procedure cbTypeFindChange(Sender: TObject);
  private
    FReplaceAll: Boolean;
    FOnFindButtonClick: TFindButtonClick;
    FOnReplaceButtonClick: TNotifyEvent;
    FFirstHeight: integer;
    FFirstCaption: string;
    FCancel: boolean;
    FStateLoaded: boolean;
    FHasDataToFind: boolean;
    FDataToFind: string;
    FFoundLine: string;           // the search that has found something (GetCurrentFind)
    FEnabled: array of Boolean;   // of the buttons, while it works
    function GetCurrentFind: string;
    function GetCurrentReplace: string;
    function GetConfigIntFind: PtrInt;
    function GetConfigIntReplace: PtrInt;
    // the chosen type, nil for hex bytes and for a text
    function FindType: TDataType;
    function ReplaceType: TDataType;
    // the bytes of a value as the hex text of the search, EConvertError if it is none
    function ValueHex(AType: TDataType; const AText: string): string;
    // tells the user what is wrong with the text to find or to replace with
    function CheckData(cb: TTHComboBox; AType: TDataType; AllowEmpty: Boolean): Boolean;
    // the same for both before a replacement, which searches again
    function CheckReplace: Boolean;
    procedure FRHandler(const Working: boolean);
    // nothing has been found with the search as it is now: no hit to replace
    procedure SearchChanged;
    // all can be replaced without a search before
    function CanReplaceAll: Boolean;
    procedure UpdateCheckBoxes;
    // a drive has no end that the search would soon reach
    procedure UpdateWrap;
    procedure UpdateHeight;
    function GetCancel: boolean;
    procedure SetDataToFind(const Value: string);
    procedure SetDataToReplace(const Value: string);
  protected
    procedure ShowFormHelp; override;
    procedure LoadState; override;
    procedure SaveState; override;
    // the editor that is searched shows the lower nibble first, and hex text is meant so
    function SwapsNibbles: Boolean; virtual;
  public
    property OnFindButtonClick: TFindButtonClick read FOnFindButtonClick write
      FOnFindButtonClick;
    property OnReplaceButtonClick: TNotifyEvent read FOnReplaceButtonClick write
      FOnReplaceButtonClick;
    procedure GetFindOptions(var Rec: TFindReplaceRec);
    procedure GetReplaceOptions(var Rec: TFindReplaceRec);
    procedure NoReplace(bAllowReplace: boolean = True);
    // a window that lists all hits has no order; one that does not search the editor nothing of it
    procedure NoSearchOrder(AInSelection: Boolean);
    // the selection is what the last search has found, and may be replaced
    procedure HitSelected(Value: Boolean);
    property Cancelled: Boolean read GetCancel write FCancel;
    procedure ModalOK(Sender: TObject; var bCanReplace: boolean);
    procedure Loaded; override;
    procedure NoRegExp;
    property DataToFind: string write SetDataToFind;
    property DataToReplace: string write SetDataToReplace;
  end;

function HavedlgFindReplace: boolean;
function dlgFindReplace: TdlgFindReplace;
// a line of the stored lists; False if its type does not exist any more
function ReadStoredLine(S: string; out Text: string; out Config: PtrInt): Boolean;

var
  dlgFindReplaceOnFindButtonClick: TFindButtonClick = nil;
  dlgFindReplaceOnReplaceButtonClick: TNotifyEvent = nil;

implementation

uses uStrings, uDataConv, ffmChild,
  uPersistence, uHelpIndices, THAnsiText;

{$R *.lfm}

resourcestring
  STR_HEX_BYTES = 'Hex bytes';
  STR_DATA_TYPE = 'Data type';
  STR_TEXT_MODE = 'Text mode';
  STR_ERR_NO_VALUE = 'This is no value of the type "%s" (%s).';

const
  // what is stored with a text, above the bits of the text mode
  CFG_BIG_ENDIAN = PtrInt(1) shl 40;
  CFG_TYPE_SHIFT = 41; // index in the list of types; only while the program runs
  CFG_TYPE_MASK = PtrInt($FF) shl CFG_TYPE_SHIFT;
  CFG_WILDCARD_IS_CHAR = PtrInt(1) shl 49;
  // the check marks of the order, the same for each text
  CFG_ORDER = 'Order';

var
  _fm: TdlgFindReplace = nil;

function dlgFindReplace: TdlgFindReplace;
begin
  if _fm = nil then
  begin
    _fm := TDlgFindReplace.Create(Application);
    _fm.OnFindButtonClick := dlgFindReplaceOnFindButtonClick;
    _fm.OnReplaceButtonClick := dlgFindReplaceOnReplaceButtonClick;
  end;
  Result := _fm;
end;

function HavedlgFindReplace: boolean;
begin
  Result := _fm <> nil;
end;


procedure TdlgFindReplace.cbFindChange(Sender: TObject);
begin
  BtnFind.Enabled := cbFind.Text <> '';
  // nothing to find: nothing to replace either
  btnReplaceShow.Enabled := btnFind.Enabled;
  if not btnFind.Enabled then
    cbModeFind.ItemIndex := 0;
  SearchChanged;
end;

function TdlgFindReplace.CanReplaceAll: Boolean;
begin
  Result := (cbFind.Text <> '') and HasCurrentHChild and not CurrentHEditor.ReadOnlyView;
end;

procedure TdlgFindReplace.SearchChanged;
begin
  if FEnabled = nil then
    btnReplaceAll.Enabled := CanReplaceAll;
  if FFoundLine = GetCurrentFind then
    Exit;
  FFoundLine := '';
  btnReplace.Enabled := False;
end;

procedure TdlgFindReplace.HitSelected(Value: Boolean);
begin
  UpdateWrap;
  if FEnabled <> nil then
    Exit;
  btnReplace.Enabled := Value and (FFoundLine = GetCurrentFind);
  btnReplaceAll.Enabled := CanReplaceAll;
end;

procedure FillTypes(cb: TTHComboBox);
var
  i: Integer;
begin
  cb.Items.Add(STR_HEX_BYTES);
  for i := 0 to DataTypeCount - 1 do
    cb.Items.AddObject(DataTypes(i).Name, DataTypes(i));
  cb.ItemIndex := 0;
end;

function ChosenType(cb: TTHComboBox): TDataType;
begin
  Result := nil;
  if cb.ItemIndex > 0 then
    Result := TDataType(cb.Items.Objects[cb.ItemIndex]);
end;

// "Data type" or "Text mode", with the list that belongs to it
procedure ShowMode(Lab: TLabel; cbMode, cbType: TTHComboBox; IsText: Boolean);
begin
  cbMode.Visible := IsText;
  cbType.Visible := not IsText;
  if IsText then
  begin
    Lab.Caption := STR_TEXT_MODE;
    Lab.FocusControl := cbMode;
  end
  else
  begin
    Lab.Caption := STR_DATA_TYPE;
    Lab.FocusControl := cbType;
  end;
end;

procedure TdlgFindReplace.FormCreate(Sender: TObject);
begin
  FFirstHeight := Height;
  FFirstCaption := Caption;
  FCancel := False;
  FStateLoaded := False;
  FHasDataToFind := False;
  FillCharsets(cbModeReplace.Items, True);
  cbModeReplace.ItemIndex := 0;
  FillCharsets(cbModeFind.items, True);
  cbModeFind.ItemIndex := 0;
  FillTypes(cbTypeFind);
  FillTypes(cbTypeReplace);
  UpdateCheckBoxes;
  UpdateHeight;
end;

procedure TdlgFindReplace.btnReplaceAllClick(Sender: TObject);
begin
  WaitNoMenuKey;
  if not CanReplaceAll or not CheckReplace then
    Exit;
  FReplaceAll := True;
  // the hit is gone then
  btnReplace.Enabled := False;
  if Assigned(FOnReplaceButtonClick) then
    FOnReplaceButtonClick(self);
  SaveState;
end;

{ the term just used goes to the top of the list at once }
procedure PutOnTop(cb: TTHComboBox; Data: PtrInt);
var
  s: string;
  i: integer;
begin
  s := cb.Text;
  if s = '' then
    Exit;
  cb.Items.BeginUpdate;
  try
    for i := Pred(cb.Items.Count) downto 0 do
      if cb.Items[i] = s then
        cb.Items.Delete(i);
    cb.Items.InsertObject(0, s, TObject(Data));
    while cb.Items.Count > 10 do
      cb.Items.Delete(10);
  finally
    cb.Items.EndUpdate;
  end;
  cb.ItemIndex := 0;
end;

{ a line of the stored lists: |, the options as 16 hex digits, the id of the type
  and a colon if there is one, the text. the index of a type may change }
function StoredLine(const Text: string; Config: PtrInt): string;
var
  T: Integer;
begin
  T := (Config and CFG_TYPE_MASK) shr CFG_TYPE_SHIFT;
  Result := '|';
  if T > 0 then
    Result := Result + IntToHex(Int64(Config and not CFG_TYPE_MASK or (PtrInt(1) shl CFG_TYPE_SHIFT)), 16) +
      DataTypes(T - 1).Id + ':' + Text
  else
    Result := Result + IntToHex(Int64(Config), 16) + Text;
end;

function ReadStoredLine(S: string; out Text: string; out Config: PtrInt): Boolean;
var
  i, p: Integer;
begin
  Config := 0;
  Text := S;
  if Copy(S, 1, 1) = '|' then
  begin
    Config := StrToInt64Def('$' + Copy(S, 2, 16), 0);
    Text := Copy(S, 18, MaxInt);
  end;
  if Config and CFG_TYPE_MASK <> 0 then
  begin
    Config := Config and not CFG_TYPE_MASK;
    p := Pos(':', Text);
    for i := 0 to DataTypeCount - 1 do
      if SameText(DataTypes(i).Id, Copy(Text, 1, p - 1)) then
        Config := Config or (PtrInt(i + 1) shl CFG_TYPE_SHIFT);
    Text := Copy(Text, p + 1, MaxInt);
    if Config and CFG_TYPE_MASK = 0 then
      Exit(False);
  end;
  Result := Text <> '';
end;

procedure SaveList(Form: TdlgFindReplace; cb: TTHComboBox; const Key, Current: string);
var
  sl: TStringList;
  i: Integer;
  s: string;
begin
  sl := TStringList.Create;
  try
    sl.Text := Current;
    for i := 0 to cb.Items.Count - 1 do
    begin
      s := StoredLine(cb.Items[i], PtrInt(cb.Items.Objects[i]));
      if sl.IndexOf(s) = -1 then
        sl.Add(s);
    end;
    while sl.Count > 10 do
      sl.Delete(10);
    SaveConfigString(Form, Key, sl.Text);
  finally
    sl.Free;
  end;
end;

procedure LoadList(Form: TdlgFindReplace; cb: TTHComboBox; const Key: string);
var
  sl: TStringList;
  s, Text: string;
  Config: PtrInt;
begin
  cb.Clear;
  sl := TStringList.Create;
  try
    sl.Text := LoadConfigString(Form, Key, '');
    for s in sl do
      if ReadStoredLine(s, Text, Config) then
        cb.Items.AddObject(Text, TObject(Config));
  finally
    sl.Free;
  end;
end;

procedure TdlgFindReplace.SaveState;
begin
  if not FStateLoaded then
    Exit;
  SaveList(Self, cbFind, STR_INI_RF_FIND, GetCurrentFind);
  SaveList(Self, cbReplace, STR_INI_RF_REPLACE, GetCurrentReplace);
  SaveConfigString(Self, CFG_ORDER, IntToStr(Ord(cbBackwards.Checked) or Ord(cbInSelection.Checked) shl 1 or
    Ord(cbWrap.Checked) shl 2));
  PutOnTop(cbFind, GetConfigIntFind);
  if cbReplace.Text <> '' then
    PutOnTop(cbReplace, GetConfigIntReplace);
  if not FCancel then
    FormShow(self);
end;

procedure TdlgFindReplace.SetDataToFind(const Value: string);
begin
  if not Visible then
    FHasDataToFind := True;
  cbFindText.Checked := False;
  cbNoCase.Checked := False;
  cbUseWildcard.Checked := False;
  cbRegExp.Checked := False;
  cbTypeFind.ItemIndex := 0;
  UpdateCheckBoxes;
  FDataToFind := StrBin2Hex(Value, SwapsNibbles);
  cbFind.Text := FDataToFind;
  // setting Text does not fire OnChange, so enable the buttons here
  cbFindChange(cbFind);
end;

procedure TdlgFindReplace.SetDataToReplace(const Value: string);
begin
  cbReplaceText.Checked := False;
  cbTypeReplace.ItemIndex := 0;
  UpdateCheckBoxes;
  cbReplace.Text := StrBin2Hex(Value, SwapsNibbles);
  cbReplaceChange(cbReplace);
end;

function TdlgFindReplace.GetConfigIntFind: PtrInt;
var
  c: integer;
begin
  Result := 0;
  case cbFindText.State of
    cbUnchecked: Result := Result or 1;
    cbChecked: Result := Result or 2;
  end;
  case cbNoCase.State of
    cbUnchecked: Result := Result or 4;
    cbChecked: Result := Result or 8;
  end;
  if cbUseWildCard.Checked then
    Result := Result or 16;
  if cbRegExp.Checked then
    Result := Result or 32;
  if Copy(edWildCard.Text, 1, 1) = '''' then
    c := (256 * Byte((TextToAnsiBytes(edWildCard.Text) + '''')[2])) or 65536
  else
    c := 256 * Byte(Char(StrToIntDef('$' + edWildCard.Text, 0)));
  Result := Result or c;
  Result := Result or 64 or (CharsetToSave(cbModeFind.ItemIndex, True) shl 17);
  if FindType <> nil then
    Result := Result or PtrInt(cbTypeFind.ItemIndex) shl CFG_TYPE_SHIFT;
  if cbBigEndian.Checked then
    Result := Result or CFG_BIG_ENDIAN;
  if cbWildcardIsChar.Checked then
    Result := Result or CFG_WILDCARD_IS_CHAR;
end;

function TdlgFindReplace.GetConfigIntReplace: PtrInt;
begin
  Result := 0;
  case cbReplaceText.State of
    cbUnchecked: Result := Result or 1;
    cbChecked: Result := Result or 2;
  end;
  Result := Result or 4 or (CharsetToSave(cbModeReplace.ItemIndex, True) shl 17);
  if ReplaceType <> nil then
    Result := Result or PtrInt(cbTypeReplace.ItemIndex) shl CFG_TYPE_SHIFT;
end;

function TdlgFindReplace.GetCurrentFind: string;
begin
  Result := StoredLine(cbFind.Text, GetConfigIntFind);
end;

function TdlgFindReplace.GetCurrentReplace: string;
begin
  Result := StoredLine(cbReplace.Text, GetConfigIntReplace);
end;

procedure TdlgFindReplace.cbFindClick(Sender: TObject);
var
  i: PtrInt;
  j: byte;
begin
  if cbFind.ItemIndex > -1 then
  begin
    i := PtrInt(cbFind.Items.Objects[cbFind.ItemIndex]);
    if i and 2 <> 0 then
      cbFindText.State := cbChecked
    else
      cbFindText.State := cbUnChecked;

    if i and 4 <> 0 then
      cbNoCase.State := cbUnChecked
    else if i and 8 <> 0 then
      cbNoCase.State := cbChecked
    else
      cbNoCase.State := cbGrayed;

    cbUseWildcard.Checked := i and 16 <> 0;
    cbRegExp.Checked := i and 32 <> 0;
    j := (i and ($FF00)) shr 8;
    if i and 65536 <> 0 then
      edWildCard.Text := '''' + AnsiBytesToText(Char(j))
    else
      edWildCard.Text := IntToHex(j, 2);

    if i and 64 <> 0 then
      cbModeFind.ItemIndex := SaveToCharset(Byte(i shr 17), True)
    else
      cbModeFind.ItemIndex := 0;
    cbTypeFind.ItemIndex := (i and CFG_TYPE_MASK) shr CFG_TYPE_SHIFT;
    cbBigEndian.Checked := i and CFG_BIG_ENDIAN <> 0;
    cbWildcardIsChar.Checked := i and CFG_WILDCARD_IS_CHAR <> 0;
  end;
  btnFind.Enabled := cbFind.Text <> '';
  btnReplaceShow.Enabled := btnFind.Enabled;
  UpdateCheckBoxes;
end;

procedure TdlgFindReplace.cbReplaceClick(Sender: TObject);
var
  i: PtrInt;
begin
  if cbReplace.ItemIndex > -1 then
  begin
    i := PtrInt(cbReplace.Items.Objects[cbReplace.ItemIndex]);
    if i and 2 <> 0 then
      cbReplaceText.State := cbChecked
    else
      cbReplaceText.State := cbUnChecked;
    if i and 4 <> 0 then
      cbModeReplace.ItemIndex := SaveToCharset(Byte(i shr 17), True)
    else
      cbModeReplace.ItemIndex := 0;
    cbTypeReplace.ItemIndex := (i and CFG_TYPE_MASK) shr CFG_TYPE_SHIFT;
    UpdateCheckBoxes;
  end;
end;

procedure TdlgFindReplace.btnHelp_NoHClick(Sender: TObject);
begin
  ShowFormHelp;
end;

procedure TdlgFindReplace.ShowFormHelp;
begin
  // also for the dialogs derived from this one
  Help_Jump('tdlgfindreplace');
end;

procedure TdlgFindReplace.btnReplaceShowClick(Sender: TObject);
begin
  pnReplace.Visible := True;
  btnReplace.Visible := True;
  btnReplaceAll.Visible := True;
  btnReplaceShow.Visible := False;
  UpdateHeight;
  cbReplace.SetFocus;
  Caption := STR_FINDSLASHREPLACE;
end;

procedure TdlgFindReplace.btnFindClick(Sender: TObject);
var
  bCanReplace: boolean;
begin
  WaitNoMenuKey;
  if cbFind.Text = '' then
    Exit;
  if (cbFindText.State = cbUnChecked) and not cbRegExp.Checked and
    not CheckData(cbFind, FindType, False) then
  begin
    btnFind.Enabled := False;
    Exit;
  end;
  FCancel := False;
  SaveState;
  cbFind.SetFocus;
  if Assigned(FOnFindButtonClick) then
  begin
    try
      try
        FRHandler(True);
        FOnFindButtonClick(self, bCanReplace);
      finally
        FRHandler(False);
      end;
    except
      btnReplace.Enabled := False;
      if btnReplaceShow.Visible then
        btnReplaceShow.Enabled := False;
      raise;
    end;
    if bCanReplace then
    begin
      if btnReplaceShow.Visible then
        btnReplaceShow.Enabled := True
      else
        cbReplace.SetFocus;
      FFoundLine := GetCurrentFind;
    end;
    HitSelected(bCanReplace);
  end;
  // the main window had the focus while searching; the next term is typed
  // into the field again (the lcl puts the focus on the close button)
  if Visible and not cbReplace.Focused and cbFind.CanFocus then
    cbFind.SetFocus;
end;

procedure TdlgFindReplace.FormShow(Sender: TObject);
begin
  UpdateHeight;
  // the buttons as the text to find is now
  if cbFind.Text = '' then
    cbFindChange(cbFind);
  FCancel := False;
  try
    if Visible and cbFind.Showing and cbFind.Enabled then
      cbFind.SetFocus;
  except
  end;
end;

procedure TdlgFindReplace.LoadState;
var
  Order: Integer;
begin
  Order := StrToIntDef(LoadConfigString(Self, CFG_ORDER, ''), 0);
  cbBackwards.Checked := Order and 1 <> 0;
  cbInSelection.Checked := Order and 2 <> 0;
  cbWrap.Checked := Order and 4 <> 0;
  LoadList(Self, cbFind, STR_INI_RF_FIND);
  if cbFind.Items.Count > 0 then
  begin
    cbFind.ItemIndex := 0;
    cbFindClick(cbFind);
    btnFind.Enabled := cbFind.Text <> '';
  end;
  LoadList(Self, cbReplace, STR_INI_RF_REPLACE);
  if cbReplace.Items.Count > 0 then
  begin
    cbReplace.ItemIndex := 0;
    cbReplaceClick(cbReplace);
  end;
  FStateLoaded := True;
  if FHasDataToFind then
  begin
    FHasDataToFind := False;
    // the selection is where to search, not what
    if cbInSelection.Visible and cbInSelection.Checked and (cbFind.Items.Count > 0) then
      Exit;
    cbFindText.Checked := False;
    cbNoCase.Checked := False;
    cbUseWildcard.Checked := False;
    cbRegExp.Checked := False;
    cbTypeFind.ItemIndex := 0;
    UpdateCheckBoxes;
    cbFind.Text := FDataToFind;
    cbFindChange(cbFind);
  end;
end;

procedure TdlgFindReplace.btnCloseClick(Sender: TObject);
begin
  FCancel := True;
  Close;
end;

function TdlgFindReplace.FindType: TDataType;
begin
  Result := nil;
  if (cbFindText.State = cbUnchecked) and not cbRegExp.Checked then
    Result := ChosenType(cbTypeFind);
end;

function TdlgFindReplace.ReplaceType: TDataType;
begin
  Result := nil;
  if cbReplaceText.State = cbUnchecked then
    Result := ChosenType(cbTypeReplace);
end;

function TdlgFindReplace.SwapsNibbles: Boolean;
begin
  Result := HasCurrentHChild and CurrentHEditor.SwapNibbles;
end;

function TdlgFindReplace.ValueHex(AType: TDataType; const AText: string): string;
var
  B: TDataBytes;
begin
  if AType is TCharType then
    AType.FromText(AText, dbDec, B)
  else
    AType.FromText(Trim(AText), dbDec, B);
  if cbBigEndian.Checked then
    AType.ChangeOrder(B);
  SetString(Result, PChar(@B), AType.Size);
  Result := StrBin2Hex(Result, SwapsNibbles);
end;

function TdlgFindReplace.CheckData(cb: TTHComboBox; AType: TDataType;
  AllowEmpty: Boolean): Boolean;
var
  s, Msg: string;
begin
  Result := AllowEmpty and (cb.Text = '');
  if Result then
    Exit;
  try
    if AType <> nil then
      s := ValueHex(AType, cb.Text)
    else
      s := cb.Text;
    StrHex2Bin_Check(s, s, False, False);
    Result := True;
  except
    if AType <> nil then
      Msg := Format(STR_ERR_NO_VALUE, [AType.Name, cb.Text])
    else
      Msg := Format(STR_ERR_INVALID_HEX, [cb.Text]);
    MsgDlg(mdError, Msg, IDH_2301);
    if cb.CanFocus then
      cb.SetFocus;
  end;
end;

function TdlgFindReplace.CheckReplace: Boolean;
begin
  Result := (cbFind.Text <> '') and
    (cbFindText.Checked or cbRegExp.Checked or CheckData(cbFind, FindType, False)) and
    (cbReplaceText.Checked or CheckData(cbReplace, ReplaceType, True));
end;

procedure TdlgFindReplace.GetFindOptions(var Rec: TFindReplaceRec);
begin
  with Rec do
  begin
    StrTextToFind := cbFind.Text;
    BoolFindText := cbFindText.Checked;
    // from here on a value is hex data, also for macros and "find next"
    if (FindType <> nil) and (StrTextToFind <> '') then
      StrTextToFind := ValueHex(FindType, StrTextToFind);
    FindCharset := IndexToCharset(cbModeFind.ItemIndex, True);

    StrDataToFind := StrTextToFind;

    // any byte of a number may look like a letter
    BoolIgnoreCase := cbNoCase.Checked and (FindType = nil);
    BoolUseWildcard := cbUseWildcard.Checked and (FindType = nil);
    BoolRegExp := cbRegExp.Checked;
    BoolWildcardIsChar := BoolUseWildcard and BoolFindText and not BoolRegExp and cbWildcardIsChar.Checked;
    StrWildcard := edWildCard.Text;
    BoolBackwards := cbBackwards.Visible and cbBackwards.Checked;
    BoolInSelection := cbInSelection.Visible and cbInSelection.Checked;
    BoolWrap := cbWrap.Visible and cbWrap.Checked;
  end;
end;

procedure TdlgFindReplace.GetReplaceOptions(var Rec: TFindReplaceRec);
begin
  with Rec do
  begin

    StrTextToReplace := cbReplace.Text;
    BoolReplaceText := cbReplaceText.Checked;
    if (ReplaceType <> nil) and (StrTextToReplace <> '') then
      StrTextToReplace := ValueHex(ReplaceType, StrTextToReplace);
    ReplaceCharset := IndexToCharset(cbModeReplace.ItemIndex, True);

    StrDataToReplace := StrTextToReplace;

    BoolReplaceAll := FReplaceAll;
  end;
end;

procedure TdlgFindReplace.btnReplaceClick(Sender: TObject);
begin
  WaitNoMenuKey;
  if not CheckReplace then
    Exit;
  FReplaceAll := False;
  btnReplace.Enabled := False;
  btnFind.SetFocus;
  if Assigned(FOnReplaceButtonClick) then
  try
    FRHandler(True);
    FOnReplaceButtonClick(self);
  finally
    FRHandler(False);
  end;
  SaveState;
end;

procedure TdlgFindReplace.FormClose(Sender: TObject;
  var Action: TCloseAction);
begin
  NoReplace;
end;

procedure TdlgFindReplace.NoReplace;
begin
  btnReplaceShow.Visible := bAllowReplace;
  btnReplaceShow.Enabled := False;
  pnReplace.Visible := False;
  btnReplace.Visible := False;
  btnReplaceAll.Visible := False;
  UpdateHeight;
  FFoundLine := '';
  SearchChanged;
  Caption := FFirstCaption;
end;

procedure TdlgFindReplace.NoSearchOrder(AInSelection: Boolean);
begin
  cbBackwards.Visible := False;
  cbWrap.Visible := False;
  cbInSelection.Visible := AInSelection;
  if AInSelection then
  begin
    cbInSelection.AnchorSideLeft.Control := pnFind;
    cbInSelection.AnchorSideLeft.Side := asrLeft;
    cbInSelection.BorderSpacing.Left := cbBackwards.BorderSpacing.Left;
  end
  else
    edWildcard.BorderSpacing.Bottom := cbBackwards.BorderSpacing.Bottom;
  UpdateHeight;
end;

procedure TdlgFindReplace.UpdateWrap;
begin
  cbWrap.Enabled := not (HasCurrentHChild and CurrentHChild.IsDisk);
end;

procedure TdlgFindReplace.cbReplaceEnter(Sender: TObject);
begin
  btnFind.Default := False;
  btnReplace.Default := True;
end;

procedure TdlgFindReplace.cbReplaceExit(Sender: TObject);
begin
  btnReplace.Default := False;
  btnFind.Default := True;
end;

procedure TdlgFindReplace.FormActivate(Sender: TObject);
begin
  UpdateWrap;
  NotifyLink(lnNonModalActivated, self);
end;

procedure TdlgFindReplace.FRHandler(const Working: boolean);
var
  i: integer;
begin
  if Working then
  begin
    btnClose.Caption := 'Cancel';
    FCancel := False;
    SetLength(FEnabled, pnFooter.ControlCount);
    for i := 0 to High(FEnabled) do
      FEnabled[i] := pnFooter.Controls[i].Enabled;
  end
  else
    btnClose.Caption := '&Close';
  pnFind.Enabled := not Working;
  pnReplace.Enabled := not Working;
  for i := 0 to Pred(pnFooter.ControlCount) do
    if pnFooter.Controls[i] <> btnClose then
      pnFooter.Controls[i].Enabled := not Working and FEnabled[i];
  if not Working then
  begin
    FEnabled := nil;
    UpdateCheckBoxes;
  end;
end;

procedure TdlgFindReplace.ModalOK(Sender: TObject;
  var bCanReplace: boolean);
begin
  bCanReplace := False;
  ModalResult := mrOK;
end;

procedure TdlgFindReplace.Loaded;
begin
  inherited;
  HelpKeyword := 'tdlgfindreplace';
  FHasDataToFind := False;
end;

procedure TdlgFindReplace.cbRegExpClick(Sender: TObject);
begin
  UpdateCheckBoxes;
end;

procedure TdlgFindReplace.UpdateCheckBoxes;
var
  Value: Boolean;
begin
  Value := FindType <> nil;
  cbFindText.Enabled := not cbRegExp.Checked;
  cbNoCase.Enabled := not Value;
  cbUseWildcard.Enabled := not cbRegExp.Checked and not Value;
  edWildCard.Enabled := cbUseWildcard.Enabled;
  // hex data and values have no characters
  cbWildcardIsChar.Enabled := cbUseWildcard.Enabled and cbUseWildcard.Checked and
    (cbFindText.State <> cbUnchecked);
  ShowMode(Label3, cbModeFind, cbTypeFind,
    (cbFindText.State <> cbUnChecked) or cbRegExp.Checked);
  ShowMode(Label4, cbModeReplace, cbTypeReplace, cbReplaceText.State <> cbUnChecked);
  // also for the value to replace with
  cbBigEndian.Enabled := Value or (ReplaceType <> nil);
  cbBigEndian.Visible := cbTypeFind.Visible or cbBigEndian.Enabled;
  SearchChanged;
end;

// the form is as high as its visible parts
procedure TdlgFindReplace.UpdateHeight;
var
  H: Integer;
begin
  // the panels size themselves to their controls once laid out
  pnFind.AdjustSize;
  pnReplace.AdjustSize;
  H := pnFind.Height + pnFooter.Height;
  if pnReplace.Visible then
    Inc(H, pnReplace.Height);
  ClientHeight := H;
end;

procedure TdlgFindReplace.NoRegExp;
begin
  cbRegExp.Checked := False;
  cbRegExp.Visible := False;
  UpdateCheckBoxes;
end;

procedure TdlgFindReplace.cbFindTextClick(Sender: TObject);
begin
  if (cbFind.Text <> '') and (not btnFind.Enabled) and
    (cbFindText.State <> cbUnchecked) then
    btnFind.Enabled := True;
  UpdateCheckBoxes;
end;

procedure TdlgFindReplace.cbReplaceTextClick(Sender: TObject);
begin
  UpdateCheckBoxes;
end;


procedure TdlgFindReplace.cbModeFindChange(Sender: TObject);
begin
  cbModeReplace.ItemIndex := cbModeFind.ItemIndex;
  SearchChanged;
end;

// mostly a value is replaced by one of the same type
procedure TdlgFindReplace.cbTypeFindChange(Sender: TObject);
begin
  if Sender = cbTypeFind then
    cbTypeReplace.ItemIndex := cbTypeFind.ItemIndex;
  // a value may be valid now
  btnFind.Enabled := cbFind.Text <> '';
  UpdateCheckBoxes;
end;

procedure TdlgFindReplace.cbReplaceChange(Sender: TObject);
begin
  if cbReplace.Text = '' then
    cbModeReplace.ItemIndex := 0;
end;


function TdlgFindReplace.GetCancel: boolean;
begin
  Result := FCancel;
  FCancel := False;
end;


{ TTHComboBox }

procedure TTHComboBox.WndProc(var Message: TLMessage);
var
  s: string;
begin
  if (Message.Msg = WM_PASTE) and (Owner is TdlgFindReplace) and
    GetTHHexEditorClipboardData(s) then
    with TdlgFindReplace(Owner) do
      if (Self = cbFind) or (Self = cbReplace) then
      begin
        if Self = cbFind then
          DataToFind := s
        else
          DataToReplace := s;
        // else the edit pastes the text too
        Message.Result := 1;
        Exit;
      end;
  inherited;
end;

end.
