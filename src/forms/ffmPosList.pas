(*
  Tiny Hexer - tool window: position list
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit ffmPosList;

{$MODE DELPHI}

interface

uses
  THFields, THLists, THPanels, uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls,
  Forms, uUtils, uTaggedPositions, uDataConv, Menus, ComCtrls, ExtCtrls,
  ActnList, uMacro, StdCtrls;

type
  // OK false: the position cannot be shown, Reason says why
  TPosListSelect = procedure(Sender: TObject; const RecPos: TTaggedInt64;
    const Mouse: boolean;
    var OK: boolean; var Reason: string) of object;

  TfmPosList = class(TMTHForm)
    ToolBar1: TToolBar;
    lvPositions: TTHListView;
    Panel1: TPanel;
    meDescription: TTHMemo;
    lbDescription: TLabel;
    lbCount: TLabel;
    ibFailure: TTHInfoBar;
    ToolButton1: TToolButton;
    ToolButton2: TToolButton;
    ToolButton4: TToolButton;
    PopupMenu1: TPopupMenu;
    SelectAll1: TMenuItem;
    Delete1: TMenuItem;
    Shift1: TMenuItem;
    N1: TMenuItem;
    Copy1: TMenuItem;
    ActionList1: TActionList;
    acPosListLoad: TAction;
    acPosListSave: TAction;
    acPosListSelectAll: TAction;
    acPosListDeleteSelected: TAction;
    acPosListShiftSelected: TAction;
    acPosListCopy: TAction;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure lvPositionsData(Sender: TObject; Item: TListItem);
    procedure lvPositionsResize(Sender: TObject);
    procedure lvPositionsDblClick(Sender: TObject);
    procedure lvPositionsKeyPress(Sender: TObject; var Key: Char);
    procedure lvPositionsKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure lvPositionsDataFind(Sender: TObject; Find: TItemFind;
      const FindString: string; const FindPosition: TPoint;
      FindData: Pointer; StartIndex: Integer; Direction: TSearchDirection;
      Wrap: Boolean; var Index: Integer);
    procedure acPosListLoadExecute(Sender: TObject);
    procedure acPosListSaveExecute(Sender: TObject);
    procedure acPosListSelectAllExecute(Sender: TObject);
    procedure acPosListDeleteSelectedExecute(Sender: TObject);
    procedure acPosListShiftSelectedExecute(Sender: TObject);
    procedure acPosListCopyExecute(Sender: TObject);
    procedure acPosListSaveUpdate(Sender: TObject);
    procedure acPosListSelectAllUpdate(Sender: TObject);
    procedure acPosListDeleteSelectedUpdate(Sender: TObject);
    procedure acPosListShiftSelectedUpdate(Sender: TObject);
    procedure acPosListCopyUpdate(Sender: TObject);
  private
    FList: TTaggedPositions;
    FLastFile: string;
    // BeginUpdate: the selection before
    FUpdates: Integer;
    FUpdateEntries: TTaggedInt64Array;
    procedure UMNumberFormatChanged(var Msg: TMessage);
      message UM_NUMBERFORMATCHANGED;
    procedure ShowFailure(const Reason: string);
    procedure SetItemCount;
    procedure SetDescription(const Value: string);
    function GetDescription: string;
    function GetCount: integer;
    function GetItem(Index: integer): TTaggedInt64;
    function ListItem(Index: integer): TListItem;
    { ItemFocused of the list view may be an item without a number after the list
      got shorter. -1: none }
    function FocusedIndex: integer;
    { the list view knows only numbers, which change with the list: read the
      entries before a change and mark them afterwards. entries that are gone
      are skipped }
    function SelectedEntries: TTaggedInt64Array;
    procedure SelectEntries(const Entries: TTaggedInt64Array);
    function GetSelectedIndex(Index: integer): boolean;
    procedure SetSelectedIndex(Index: integer; const Value: boolean);


  protected
    procedure SaveList(const FName: string);
    function CountText: string;
    // the list for the reader, not to be loaded
    function AsText: string;
    function AsHtml: string;
    procedure DoSelect(const Position: TTaggedInt64; const Mouse: boolean);
    procedure SaveState; override;
    procedure LoadState; override;
  public
    function CanSave: boolean;
    // .thpl: a list that can be loaded, .htm/.html: a page like the reports, else a text
    procedure SaveToFile(const FName: string);
    // Answer: ANSWER_..., '' asks if there is a list already
    procedure LoadFromFile(const FName: string; const Answer: string = '');
    function AddPosition(const AValue, ATag: Int64): integer;
    // around many AddPosition: the list is shown once at the end
    procedure BeginUpdate;
    procedure EndUpdate;
    function ItemAsString(const Index: integer): string;
    // the selected positions, one per line
    function SelectedText: string;
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
    property Description: string read GetDescription write SetDescription;
    property Count: integer read GetCount;
    property Items[Index: integer]: TTaggedInt64 read GetItem;
    function CanSelectAll: Boolean;
    procedure SelectAll;
    function SelCount: Integer;
    procedure DeleteSelected;
    procedure ShiftSelected(const Shift: int64);

    function CanCopy: boolean;
    procedure CBCopy;

    procedure Clear;
    property Selected[Index: integer]: boolean read GetSelectedIndex write
    SetSelectedIndex;
    procedure Loaded; override;
  end;

function FmPosList: TFmPosList;
function fmPosListVisible: boolean;

var
  fmPosList_OnPositionSelect: TPosListSelect = nil;

implementation

uses StrUtils, RtlConsts, uStrings, uHelpIndices, THHtml, uReportPage,
  uPersistence, THThemeCore, CommCtrl, uCmdSpec, uCmdActions,
  THFileGate, THClipGate, uDataFile, fpjson, Math;

{$R *.lfm}

var
  _fm: TfmPosList = nil;

function fmPosList: TfmPosList;
begin
  if not Assigned(_fm) then
  try
    _fm := TfmPosList.Create(Application);
  except
    _fm := nil;
  end;
  Result := _fm;
end;

function fmPosListVisible: boolean;
begin
  Result := Assigned(_fm) and _fm.Visible;
end;

class function TfmPosList.IsMade: Boolean;
begin
  Result := Assigned(_fm);
end;

class procedure TfmPosList.GetWindow(var F: TForm);
begin
  f := fmPosList;
end;

procedure TFmPosList.FormCreate(Sender: TObject);
begin
  CmdMissingActions(ActionList1, 'PosList');
  PopupMenu1.Images := _MainImageList;
  Toolbar1.Images := _MainImageList;
  Toolbar1.DisabledImages := _MainDisabledImageList;

  FList := TTaggedPositions.Create;
  FLastFile := '';

end;

procedure TFmPosList.FormDestroy(Sender: TObject);
begin
  if _fm = Self then
    _fm := nil;
  FList.Free;
end;

procedure TFmPosList.SaveState;
begin
  inherited;
  SaveConfigString(self, STR_INI_POL_LASTFILE, FLastFile);
end;

procedure TFmPosList.LoadState;
var
  s: string;
begin
  inherited;
  s := LoadConfigString(self, STR_INI_POL_LASTFILE, FLastFile);
  if (s <> '') and FileExists(s) then
    LoadFromFile(s);
end;

procedure TFmPosList.FormActivate(Sender: TObject);
begin
  NotifyLink(lnNonModalActivated, self);
end;

procedure TfmPosList.lvPositionsData(Sender: TObject; Item: TListItem);
begin
  try
    Item.Caption := ItemAsString(Item.Index);
  except
    Item.Caption := '';
  end;
end;

// the vcl stretches an auto size column to the width of the list, the lcl
// sizes it to the items, and a virtual list has none when it is created
procedure TfmPosList.lvPositionsResize(Sender: TObject);
begin
  if lvPositions.ColumnCount > 0 then
    lvPositions.Column[0].Width := lvPositions.ClientWidth;
end;

function TfmPosList.CanSave: boolean;
begin
  Result := lvPositions.Items.Count > 0;
end;

const
  KIND = 'position list';
  KEY_DESCRIPTION = 'description';
  // each: [offset, length]
  KEY_POSITIONS = 'positions';

procedure TfmPosList.LoadFromFile(const FName, Answer: string);
var
  D: TDataFile;
  L, One: TJSONArray;
  sDesc: string;
  i: integer;
  New: TTaggedInt64Array;
  Entries: TTaggedInt64Array;
  cr: TCursor;
begin
  cr := Screen_WaitCursor;
  try
    // all of it is read first: nothing is changed by a damaged file
    D := TDataFile.Load(FName, KIND);
    try
      sDesc := D.Text(D.Root, KEY_DESCRIPTION, '');
      L := D.List(D.Root, KEY_POSITIONS);
      SetLength(New, L.Count);
      for i := 0 to L.Count - 1 do
      begin
        if L.Types[i] <> jtArray then
          D.Bad(KEY_POSITIONS);
        One := L.Arrays[i];
        New[i].Value := D.NumberAt(One, 0, KEY_POSITIONS);
        New[i].Tag := D.NumberAt(One, 1, KEY_POSITIONS);
      end;
    finally
      D.Free;
    end;
    if (FList.Count > 0) and (Answer <> ANSWER_APPEND) then
    begin
      if Answer = ANSWER_REPLACE then
        i := mrYes
      else
        i := MsgDlg(mdConfirmYNC, STR_POL_CONFIRMLOAD, IDH_2200);
      case i of
        mrCancel: Abort;
        mrYes:
          begin
            Clear;
            // it belongs to the old list
            meDescription.Clear;
          end;
      end;
    end;
    Entries := SelectedEntries;
    try
      for i := 0 to High(New) do
      begin
        if (i mod 2000) = 0 then
          LShowProgress(Get_Percent(i + 1, Length(New)));
        FList.Add(New[i].Value, New[i].Tag);
      end;
    finally
      LShowProgress(-1);
    end;
    if sDesc <> '' then
      meDescription.Text := sDesc;
    SetItemCount;
    SelectEntries(Entries);
    FLastFile := FName;
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TfmPosList.SaveList(const FName: string);
var
  D: TDataFile;
  L: TJSONArray;
  i: Integer;
begin
  D := TDataFile.Create(KIND);
  try
    if Trim(meDescription.Text) <> '' then
      D.Root.Add(KEY_DESCRIPTION, Trim(meDescription.Text));
    L := TJSONArray.Create;
    D.Root.Add(KEY_POSITIONS, L);
    for i := 0 to FList.Count - 1 do
      L.Add(TJSONArray.Create([FList[i].Value, FList[i].Tag]));
    D.Save(FName);
  finally
    D.Free;
  end;
  FLastFile := FName;
end;

function TfmPosList.CountText: string;
begin
  if FList.Count = 1 then
    Result := STR_POL_COUNT_S
  else
    Result := Format(STR_POL_COUNT_M, [FList.Count]);
end;

// numbered and right aligned, the size in brackets
function TfmPosList.AsText: string;
var
  Values: array of string;
  i, Width, NumWidth: Integer;
  Line: string;
begin
  Result := STR_POL_TITLE + #13#10;
  if Trim(meDescription.Text) <> '' then
    Result := Result + #13#10 + Trim(meDescription.Text) + #13#10;
  Result := Result + #13#10 + CountText + #13#10 + #13#10;
  Values := nil;
  SetLength(Values, FList.Count);
  Width := 0;
  for i := 0 to FList.Count - 1 do
  begin
    Values[i] := Number2String(FList[i].Value);
    Width := Max(Width, Length(Values[i]));
  end;
  NumWidth := Length(IntToStr(FList.Count)) + 1;
  for i := 0 to FList.Count - 1 do
  begin
    Line := Format('%*s  %*s', [NumWidth, IntToStr(i + 1) + '.', Width, Values[i]]);
    if FList[i].Tag <> 0 then
      Line := Line + ' (' + Number2String(FList[i].Tag) + ')';
    Result := Result + Line + #13#10;
  end;
end;

function TfmPosList.AsHtml: string;
var
  Body, Size: string;
  i: Integer;
begin
  Body := '';
  if Trim(meDescription.Text) <> '' then
    Body := '<p>' + StringReplace(HtmlEscape(AdjustLineBreaks(Trim(meDescription.Text), tlbsCRLF)),
      #13#10, '<br>'#13#10, [rfReplaceAll]) + '</p>'#13#10;
  Body := Body + '<p class="muted">' + CountText + '</p>'#13#10 +
    '<table class="lines"><tr><th class="n">#</th><th class="n">Position</th><th class="n">Size</th></tr>'#13#10;
  for i := 0 to FList.Count - 1 do
  begin
    Size := '';
    if FList[i].Tag <> 0 then
      Size := Number2String(FList[i].Tag);
    Body := Body + '<tr><td class="n">' + IntToStr(i + 1) + '</td><td class="n mono">' +
      HtmlEscape(Number2String(FList[i].Value)) + '</td><td class="n mono">' + HtmlEscape(Size) + '</td></tr>'#13#10;
  end;
  Result := ReportPage(STR_POL_TITLE, Body + '</table>');
end;

procedure TfmPosList.SaveToFile(const FName: string);
var
  Save: TGateSave;
  Ext, S: string;
  cr: TCursor;
begin
  cr := Screen_WaitCursor;
  try
    Ext := LowerCase(ExtractFileExt(FName));
    if Ext = '.thpl' then
    begin
      SaveList(FName);
      Exit;
    end;
    if (Ext = '.htm') or (Ext = '.html') then
      S := AsHtml
    else
      S := AsText;
    Save := TGateSave.Create(FName);
    try
      Save.Stream.WriteBuffer(S[1], Length(S));
      Save.Commit('');
    finally
      Save.Free;
    end;
  finally
    Screen.Cursor := cr;
  end;
end;

function TfmPosList.AddPosition(const AValue, ATag: Int64): integer;
var
  temp: TTaggedInt64;
  Entries: TTaggedInt64Array;
  Index: Integer;
begin
  temp.Value := AValue;
  temp.Tag := ATag;
  if FUpdates > 0 then
    Exit(FList.Add(AValue, ATag));
  Entries := nil;
  // at the end no number changes
  if (not FList.Find(temp, Index)) and (Index < FList.Count) then
    Entries := SelectedEntries;
  Result := FList.Add(AValue, ATag);
  SetItemCount;
  if Entries <> nil then
    SelectEntries(Entries);
end;

procedure TfmPosList.BeginUpdate;
begin
  if FUpdates = 0 then
    FUpdateEntries := SelectedEntries;
  Inc(FUpdates);
end;

procedure TfmPosList.EndUpdate;
begin
  Dec(FUpdates);
  if FUpdates > 0 then
    Exit;
  SetItemCount;
  if FUpdateEntries <> nil then
    SelectEntries(FUpdateEntries);
  FUpdateEntries := nil;
end;

procedure TfmPosList.UMNumberFormatChanged(var Msg: TMessage);
begin
  if Visible then
    lvPositions.Invalidate;
end;

procedure TfmPosList.lvPositionsDblClick(Sender: TObject);
begin
  if FocusedIndex >= 0 then
    DoSelect(FList[FocusedIndex], True);
end;

procedure TfmPosList.lvPositionsKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  try
    if FocusedIndex >= 0 then
      DoSelect(FList[FocusedIndex], False);
  finally
    Key := #0;
  end
  else if Key = ^A then
    SelectAll;
end;

procedure TfmPosList.DoSelect(const Position: TTaggedInt64; const Mouse:
  boolean);
var
  bOK: Boolean;
  sReason: string;
begin
  bOK := False;
  sReason := '';
  if Assigned(fmPosList_OnPositionSelect) then
  begin
    bOK := True;
    fmPosList_OnPositionSelect(self, Position, Mouse, bOK, sReason);
  end;
  if bOK then
    ibFailure.Visible := False
  else
    ShowFailure(sReason);
end;

{ a hint above the item count; it stays until the next position is shown }
procedure TfmPosList.ShowFailure(const Reason: string);
begin
  ibFailure.Caption := Reason;
  // above the item count: both are aligned to the bottom, the upper one first
  if Reason <> '' then
    ibFailure.Top := lbCount.Top - ibFailure.Height;
  ibFailure.Visible := Reason <> '';
  if Reason = '' then
    Beep;
end;

function TfmPosList.CanSelectAll: Boolean;
begin
  Result := FList.Count > 0;
end;

procedure TfmPosList.SelectAll;
begin
  lvPositions.SelectAll;
end;

function TfmPosList.SelCount: Integer;
begin
  Result := lvPositions.SelCount;
end;

procedure TfmPosList.DeleteSelected;
var
  i: integer;
  cr: TCursor;
begin
  if Bool(SelCount) then
  begin
    cr := Screen_WaitCursor;
    with lvPositions, lvPositions.Items do
    try
      for i := Pred(Count) downto 0 do
        if Items[i].Selected then
          FList.Delete(i);
    finally
      SetItemCount;
      // the numbers now belong to other entries
      SelectEntries(nil);
      if Count = 0 then
        FLastFile := '';
      Screen.Cursor := cr;
    end;
  end;
end;

procedure TfmPosList.ShiftSelected(const Shift: int64);
var
  l: TTaggedPositions;
  i: integer;
  t: TTaggedInt64;
  Entries: TTaggedInt64Array;
  cr: TCursor;
begin
  if Bool(SelCount) then
    with lvPositions, lvPositions.Items do
    begin
      cr := Screen_WaitCursor;
      Entries := SelectedEntries;
      for i := 0 to High(Entries) do
        Entries[i].Value := Entries[i].Value + Shift;
      try
        l := TTaggedPositions.Create;
        try
          for i := 0 to Pred(Count) do
            if Items[i].Selected then
            begin
              t.Tag := FList[i].Tag;
              t.Value := FList[i].Value + Shift;
              l.Add(t.Value, t.Tag)
            end
            else
              l.Add(FList[i].Value, FList[i].Tag)
        finally
          FList.Free;
          FList := l;
        end;
      finally
        Screen.Cursor := cr;
        SetItemCount;
        SelectEntries(Entries);
      end;
    end;
end;

procedure TfmPosList.lvPositionsKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    DeleteSelected;
  end;
end;

function TfmPosList.CanCopy: boolean;
begin
  Result := lvPositions.SelCount > 0;
end;

function TfmPosList.SelectedText: string;
var
  i: Integer;
  B: TStringBuilder;
begin
  B := TStringBuilder.Create;
  try
    for i := 0 to Pred(lvPositions.Items.Count) do
      if ListItem(i).Selected then
      begin
        if B.Length > 0 then
          B.Append(#13#10);
        B.Append(ItemAsString(i));
      end;
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

procedure TfmPosList.CBCopy;
var
  s: string;
  cr: TCursor;
begin
  cr := Screen_WaitCursor;
  try
    s := SelectedText;
    if s <> '' then
      SetClipText(s);
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TfmPosList.Clear;
begin
  FList.Clear;
  lvPositions.Items.Count := 0;
  FUpdateEntries := nil;
  FLastFile := '';
end;

procedure TfmPosList.lvPositionsDataFind(Sender: TObject; Find: TItemFind;
  const FindString: string; const FindPosition: TPoint;
  FindData: Pointer; StartIndex: Integer; Direction: TSearchDirection;
  Wrap: Boolean; var Index: Integer);
var
  i, n, LCount: Integer;
begin
  if not (Find in [ifPartialString, ifExactString]) then
    Exit;
  // the list view may start behind the last entry
  if (StartIndex < 0) or (Wrap and (StartIndex >= FList.Count)) then
    StartIndex := 0;
  LCount := FList.Count - StartIndex;
  if Wrap then
    LCount := FList.Count;
  for n := 0 to LCount - 1 do
  begin
    i := (StartIndex + n) mod FList.Count;
    if AnsiStartsText(FindString, ItemAsString(i)) then
    begin
      Index := i;
      Exit;
    end;
  end;
end;

procedure TfmPosList.SetItemCount;
begin
  lvPositions.Items.Count := FList.Count;
  if Visible then
    lvPositions.Invalidate;
  if FList.Count = 1 then
    lbCount.Caption := STR_POL_COUNT_S
  else
    lbCount.Caption := Format(STR_POL_COUNT_M, [FList.Count]);
end;

procedure TfmPosList.SetDescription(const Value: string);
begin
  meDescription.Text := Value;
end;

function TfmPosList.GetDescription: string;
begin
  Result := meDescription.Text;
end;

function TfmPosList.GetCount: integer;
begin
  Result := FList.Count;
end;

function TfmPosList.GetItem(Index: integer): TTaggedInt64;
var
  Temp: TTaggedInt64;
begin
  if Index = -1 then
  begin
    Temp.Value := -1;
    Temp.Tag := 0;
    if FocusedIndex >= 0 then
      Result := FList[FocusedIndex]
    else
      Result := Temp
  end
  else
    Result := FList[index];
end;

function TfmPosList.FocusedIndex: integer;
begin
  Result := -1;
  if lvPositions.ItemFocused <> nil then
    Result := lvPositions.ItemFocused.Index;
  if Result >= FList.Count then
    Result := -1;
end;

function TfmPosList.SelectedEntries: TTaggedInt64Array;
var
  i, n: Integer;
begin
  Result := nil;
  if (not lvPositions.HandleAllocated) or (SelCount = 0) then
    Exit;
  SetLength(Result, SelCount);
  n := 0;
  i := ListView_GetNextItem(lvPositions.Handle, -1, LVNI_SELECTED);
  while (i >= 0) and (i < FList.Count) and (n < Length(Result)) do
  begin
    Result[n] := FList[i];
    Inc(n);
    i := ListView_GetNextItem(lvPositions.Handle, i, LVNI_SELECTED);
  end;
  SetLength(Result, n);
end;

procedure TfmPosList.SelectEntries(const Entries: TTaggedInt64Array);
var
  i, Index: Integer;
begin
  lvPositions.ClearSelection;
  for i := 0 to High(Entries) do
    if FList.Find(Entries[i], Index) then
      lvPositions.Items[Index].Selected := True;
end;

function TfmPosList.ListItem(Index: integer): TListItem;
begin
  if (Index < 0) or (Index >= lvPositions.Items.Count) then
    raise EListError.CreateFmt(SListIndexError, [Index]);
  Result := lvPositions.Items[Index];
end;

function TfmPosList.GetSelectedIndex(Index: integer): boolean;
begin
  if Index = -1 then
  begin
    if FocusedIndex >= 0 then
      Result := ListItem(FocusedIndex).Selected
    else
      Result := False
  end
  else
    Result := ListItem(Index).Selected;
end;

procedure TfmPosList.SetSelectedIndex(Index: integer; const Value: boolean);
begin
  if Index = -1 then
  begin
    if FocusedIndex >= 0 then
      ListItem(FocusedIndex).Selected := Value
  end
  else
    ListItem(Index).Selected := Value;
end;

function TfmPosList.ItemAsString(const Index: integer): string;
begin
  with FList[Index] do
  begin
    Result := Number2String(Value);
    if Tag <> 0 then
      Result := Result + ' (' + Number2String(Tag) + ')';
  end;
end;

procedure TfmPosList.acPosListLoadExecute(Sender: TObject);
var
  str, Answer: string;
begin
  if LOpen_Dialog(STR_LOAD_POSLIST_TITLE, STR_LOAD_POSLIST_FILTER, str) then
  begin
    if not (Assigned(LScriptArg) and LScriptArg(Answer)) then
      Answer := '';
    LoadFromFile(str, CheckAnswer(Answer, [ANSWER_REPLACE, ANSWER_APPEND]));
  end;
end;

procedure TfmPosList.acPosListSaveExecute(Sender: TObject);
var
  str: string;
begin
  if LSave_Dialog(STR_SAVE_POSLIST_TITLE, STR_SAVE_POSLIST_FILTER, str) then
    SaveToFile(str);
end;

procedure TfmPosList.acPosListSelectAllExecute(Sender: TObject);
begin
  SelectAll;
end;

procedure TfmPosList.acPosListDeleteSelectedExecute(Sender: TObject);
begin
  DeleteSelected;
end;

procedure TfmPosList.acPosListShiftSelectedExecute(Sender: TObject);
var
  s: string;
  i: int64;
  p: TPositionType;
begin
  if ((Assigned(LScriptArg) and LScriptArg(s)) or CalcInputQuery(STR_POLT_SHIFT, STR_POL_SHIFT, '-', s)) and
    (s <> '') then
  begin
    GetPositionAndType64(s, i, p);
    if (p = ptMinus) and (i > 0) then
      i := -i;
    ShiftSelected(i);
  end;
end;

procedure TfmPosList.acPosListCopyExecute(Sender: TObject);
begin

  CBCopy;

end;

procedure TfmPosList.acPosListSaveUpdate(Sender: TObject);
begin
  acPosListSave.Enabled := CanSave;
end;

procedure TfmPosList.acPosListSelectAllUpdate(Sender: TObject);
begin
  acPosListSelectAll.Enabled := CanSelectAll;
end;

procedure TfmPosList.acPosListDeleteSelectedUpdate(Sender: TObject);
begin
  acPosListDeleteSelected.Enabled := SelCount > 0;
end;

procedure TfmPosList.acPosListShiftSelectedUpdate(Sender: TObject);
begin
  acPosListShiftSelected.Enabled := SelCount > 0;
end;

procedure TfmPosList.acPosListCopyUpdate(Sender: TObject);
begin

  acPosListCopy.Enabled := CanCopy;

end;

procedure TfmPosList.Loaded;
begin
  inherited;
  NoMacros(ActionList1);
end;

initialization
  // the commands for scripts
  CmdAddWindow('PosList', 'PosListLoad', 'file',
    'Loads the position list from a file.', 'read-file, change-editor');
  CmdAddWindow('PosList', 'PosListSave', 'file',
    'Saves the position list to a file.', 'write-file');
  CmdAddWindow('PosList', 'PosListSelectAll', 'edit',
    'Selects all positions of the list.', 'ui');
  CmdAddWindow('PosList', 'PosListDeleteSelected', 'edit',
    'Removes the selected positions from the list.', 'change-editor');
  CmdAddWindow('PosList', 'PosListShiftSelected', 'edit',
    'Shifts the selected positions by an offset (parameter 1, may be negative).',
    'change-editor');
  CmdAddWindow('PosList', 'PosListCopy', 'edit',
    'Copies the selected positions to the clipboard.', 'write-clipboard');

end.
