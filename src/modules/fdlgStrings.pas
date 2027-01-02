(*
  Tiny Hexer - module: the tool window for the strings in the data
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the search itself is in uExtractStrings. a click on a row selects the text in
  its editor. the list belongs to the editor that was searched: it is empty when
  that one is closed
*)
unit fdlgStrings;

{$mode delphi}

interface

uses
  THFields, THLists, THButtons, THPanels, Classes, Controls, Forms, StdCtrls,
  ComCtrls, ExtCtrls, Menus, THHexEditor, THHexEditorEx, uExtractStrings,
  uModules, uMTHForm;

type
  TdlgStrings = class(TMTHForm)
    lbCharset: TLabel;
    cbCharset: TTHComboBox;
    lbMinLength: TLabel;
    edMinLength: TTHEdit;
    lbRange: TLabel;
    cbRange: TTHComboBox;
    btnSearch: TTHButton;
    btnMore: TTHButton;
    lbChars: TLabel;
    edChars: TTHEdit;
    lbStartChars: TLabel;
    edStartChars: TTHEdit;
    edFilter: TTHEdit;
    lbCount: TLabel;
    ibNotice: TTHInfoBar;
    btnContinue: TTHButton;
    lvFound: TTHListView;
    pmFound: TPopupMenu;
    miCopyText: TMenuItem;
    miCopyRows: TMenuItem;
    miSave: TMenuItem;
    miAddPositions: TMenuItem;
    tmFilter: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormHide(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure lvFoundResize(Sender: TObject);
    procedure FieldKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnSearchClick(Sender: TObject);
    procedure btnContinueClick(Sender: TObject);
    procedure btnMoreClick(Sender: TObject);
    procedure edFilterChange(Sender: TObject);
    procedure edFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure tmFilterTimer(Sender: TObject);
    procedure lvFoundData(Sender: TObject; Item: TListItem);
    procedure lvFoundColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvFoundSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvFoundClick(Sender: TObject);
    procedure lvFoundDblClick(Sender: TObject);
    procedure lvFoundKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure pmFoundPopup(Sender: TObject);
    procedure miCopyTextClick(Sender: TObject);
    procedure miCopyRowsClick(Sender: TObject);
    procedure miSaveClick(Sender: TObject);
    procedure miAddPositionsClick(Sender: TObject);
  private
    // of the last search
    FEditor: TTHHexEditorEx;
    FParams: TExtractParams;
    FFound: TFoundStrings;
    // the rows of the list: indexes of FFound
    FRows: array of Integer;
    FSortColumn: Integer;
    FSortDown: Boolean;
    FMore: Boolean;     // there are texts behind the last one
    FChanged: Boolean;  // the data, since the search
    FSearching: Boolean;
    FArranging: Boolean;
    procedure FieldsToParams(out Params: TExtractParams);
    procedure ParamsToFields(const Params: TExtractParams);
    procedure Search(const Params: TExtractParams);
    procedure SearchOn;
    procedure RunSearch(const Params: TExtractParams; out Found: TFoundStrings);
    procedure ShowProgress(const Max, Current: Int64);
    procedure Clear;
    procedure UpdateRows;
    procedure SortRows;
    procedure UpdateNotice;
    procedure ShowError(const Msg: string);
    procedure Arrange;
    procedure SelectText(Row: Integer; Focus: Boolean);
    function WholeText(const F: TFoundString): string;
    function RowText(const F: TFoundString): string;
    function SelectedRows: TFoundStrings;
  protected
    function StateName: string; override;
  public
    procedure LoadValues; override;
    procedure SaveValues; override;
    destructor Destroy; override;
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
  end;

  TStringsWindow = class(TModule)
  private
    // with parameters: searches
    procedure Execute(Sender: TObject);
  public
    class function Name: string; override;
    procedure Stop; override;
    procedure LoadSettings; override;
    procedure SaveSettings; override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  Windows, SysUtils, Math, StrUtils, CommCtrl, LCLType, THClipGate, THFileGate,
  THCharsets,
  uCmdSpec, uDataConv, uMacro, uPersistence;

{$R *.lfm}

const
  CMD_STRINGS = 'EditExtractStrings';
  SECTION = 'Strings';
  // then it waits for "Continue"
  MAX_FOUND = 100000;
  // characters kept of a text, the rest is read again when it is needed
  MAX_KEPT = 1000;
  // characters a list view shows
  MAX_SHOWN = 250;

  COL_LENGTH = 1;
  COL_CHARSET = 2;
  COL_TEXT = 3;

  // in the order of the character set list
  CHARSETS: array[0..9] of string = ('ascii+utf16', 'utf16', 'utf8', 'ascii', 'ansi',
    'dos', 'mac', 'ebcdic', 'custom', 'editor');

  RANGE_FILE = 0;
  RANGE_CURSOR = 1;
  RANGE_SELECTION = 2;

resourcestring
  STR_STRINGS = 'Extract strings';
  STR_STRINGS_HINT = 'Show/hide the window that finds texts in the data';
  STR_ASCII = 'ASCII';
  STR_UTF16 = 'UTF-16';
  STR_BOTH = 'ASCII + UTF-16';
  STR_CUSTOM = 'Custom character set';
  STR_EDITOR = 'As shown in the editor';
  STR_CHARS_HINT = 'Escapes: ?QM = ?, ?SP = space, ?HT = tab, ?VT, ?LF, ?FF, ?CR,'#13#10 +
    '?X0041 = the character with this code (four hex digits)';
  STR_FOUND = '%s found';
  STR_FOUND_OF = '%s of %s';
  STR_FOUND_IN = '%s, %s - %s';
  STR_NOFILE = 'No file is open.';
  STR_NOSELECTION = 'Nothing is selected.';
  STR_BADLENGTH = 'The minimum length must be a number from 1 on.';
  STR_BADNUMBER = 'Not a number: %s';
  STR_CANCELLED = 'Cancelled. These are the texts found so far.';
  STR_STOPPED = 'Stopped after %s texts.';
  STR_DATACHANGED = 'The data have been changed since the search, positions may be wrong.';
  STR_OUTSIDE = 'This position is not in the data any more.';
  STR_SAVE = 'Save list as text file';
  STR_SAVE_FILTER = 'Text files|*.txt|All files|*.*';
  STR_COLUMNS = 'Position'#9'Length'#9'Text';

var
  Host: IModuleHost = nil;
  dlgStrings: TdlgStrings = nil;

class function TdlgStrings.IsMade: Boolean;
begin
  Result := Assigned(dlgStrings);
end;

class procedure TdlgStrings.GetWindow(var F: TForm);
begin
  if dlgStrings = nil then
    dlgStrings := TdlgStrings.Create(Application);
  F := dlgStrings;
end;

function CountText(Value: Int64): string;
begin
  Result := Format('%.0n', [Value * 1.0]);
end;

{ TStringsWindow }

class function TStringsWindow.Name: string;
begin
  Result := 'strings';
end;

procedure TStringsWindow.Stop;
begin
  Host := nil;
end;

procedure TStringsWindow.LoadSettings;
begin
  if TdlgStrings.IsMade then
    dlgStrings.LoadValues;
end;

procedure TStringsWindow.SaveSettings;
begin
  if TdlgStrings.IsMade then
    dlgStrings.SaveValues;
end;

procedure TStringsWindow.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  if not TdlgStrings.IsMade then
    Exit;
  case AEvent of
    meEditorClose:
      if Editor = dlgStrings.FEditor then
        dlgStrings.Clear;
    meEditorChanged:
      if (Editor <> nil) and (Editor = dlgStrings.FEditor) and
        not dlgStrings.FChanged and (dlgStrings.FFound <> nil) then
      begin
        dlgStrings.FChanged := True;
        dlgStrings.UpdateNotice;
      end;
    meNumberFormat: dlgStrings.UpdateRows;
  end;
end;

procedure TStringsWindow.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
  Win: TToolWindow;
begin
  fdlgStrings.Host := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_STRINGS;
  Cmd.Caption := STR_STRINGS;
  Cmd.Hint := STR_STRINGS_HINT;
  Cmd.Beside := 'EditFindStore';
  Cmd.Place := mpBelow;
  Win := Default(TToolWindow);
  Win.Key := TdlgStrings.ClassName;
  Win.Section := SECTION;
  Win.Shown := 'Visible';
  Win.ValueSection := SECTION;
  Win.Values := 'Charset MinLength Range Chars StartChars More';
  Win.IsForm := TdlgStrings.IsMade;
  Win.GetForm := TdlgStrings.GetWindow;
  Win.OnExecute := Execute;
  Host.AddWindow(Cmd, Win);
end;

{ character set (a name), minimum length, characters, first characters, start,
  length, maximum number, sort: as in EXTRACTSTRINGS }
procedure TStringsWindow.Execute(Sender: TObject);
var
  P: TExtractParams;
  S, Cs: string;

  // '' is the default
  function NextNumber(const Default: Int64): Int64;
  begin
    if not Host.NextArg(S) or (S = '') then
      Exit(Default);
    try
      Result := CheckRadixToInt64(S);
    except
      raise Exception.CreateFmt(STR_BADNUMBER, [S]);
    end;
  end;

begin
  P := DefExtractParams;
  if not Host.NextArg(Cs) or (Cs = '') then
    Cs := CHARSETS[0];
  P.MinLength := EnsureRange(NextNumber(P.MinLength), 1, MaxInt);
  if Host.NextArg(S) and (S <> '') then
    P.Chars := S;
  if Host.NextArg(S) then
    P.StartChars := S;
  P.From := Max(0, NextNumber(0));
  P.Length := NextNumber(-1);
  P.MaxResults := EnsureRange(NextNumber(MAX_FOUND), 1, MaxInt);
  P.Sort := Host.NextFlag(False);
  if Host.CurrentEditor = nil then
    raise Exception.Create(STR_NOFILE);
  dlgStrings.cbCharset.ItemIndex := Max(0, AnsiIndexText(Cs, CHARSETS));
  if not AnsiMatchText(Cs, CHARSETS) then
    raise Exception.CreateFmt(SE_CHARSET, [Cs]);
  dlgStrings.ParamsToFields(P);
  with Sender as TAction do
  begin
    AddParameter(LowerCase(Cs));
    AddParameter(P.MinLength);
    AddParameter(P.Chars);
    AddParameter(P.StartChars);
    AddParameter(P.From);
    AddParameter(P.Length);
    AddParameter(P.MaxResults);
    AddParameter(P.Sort);
  end;
  dlgStrings.Search(P);
end;

{ TdlgStrings }

destructor TdlgStrings.Destroy;
begin
  inherited;
  if dlgStrings = Self then
    dlgStrings := nil;
end;

function TdlgStrings.StateName: string;
begin
  Result := ClassName;
end;

procedure TdlgStrings.FormCreate(Sender: TObject);
begin
  with cbCharset.Items do
  begin
    Add(STR_BOTH);
    Add(STR_UTF16);
    Add(TH_UTF8);
    Add(STR_ASCII);
    Add('ANSI');
    Add('DOS');
    Add('Macintosh');
    Add('EBCDIC');
    Add(STR_CUSTOM);
    Add(STR_EDITOR);
  end;
  edChars.Hint := STR_CHARS_HINT;
  edStartChars.Hint := STR_CHARS_HINT;
  LoadValues;
  UpdateRows;
end;

procedure TdlgStrings.FormShow(Sender: TObject);
begin
  Arrange;
end;

procedure TdlgStrings.FormHide(Sender: TObject);
begin
  SaveValues;
end;

procedure TdlgStrings.FormResize(Sender: TObject);
begin
  Arrange;
end;

procedure TdlgStrings.LoadValues;
begin
  cbCharset.ItemIndex := Max(0, AnsiIndexText(LoadConfigString(nil, 'Charset', '',
    SECTION), CHARSETS));
  edMinLength.Text := IntToStr(LoadOptionInt(SECTION, 'MinLength', DEF_STRING_LENGTH));
  cbRange.ItemIndex := EnsureRange(LoadOptionInt(SECTION, 'Range', RANGE_FILE),
    RANGE_FILE, RANGE_SELECTION);
  edChars.Text := LoadConfigString(nil, 'Chars', DEF_STRING_CHARS, SECTION);
  edStartChars.Text := LoadConfigString(nil, 'StartChars', '', SECTION);
  btnMore.Expanded := LoadOptionInt(SECTION, 'More', 0) <> 0;
  Arrange;
end;

procedure TdlgStrings.SaveValues;
begin
  SaveConfigString(nil, 'Charset', CHARSETS[Max(0, cbCharset.ItemIndex)], SECTION);
  SaveOptionInt(SECTION, 'MinLength', StrToInt64Def(edMinLength.Text, DEF_STRING_LENGTH));
  SaveOptionInt(SECTION, 'Range', cbRange.ItemIndex);
  SaveConfigString(nil, 'Chars', edChars.Text, SECTION);
  SaveConfigString(nil, 'StartChars', edStartChars.Text, SECTION);
  SaveOptionInt(SECTION, 'More', Ord(btnMore.Expanded));
end;

{ the window is also a narrow one at the side of the workspace: the fields go to
  the next line where there is no room }
{ the text gets what the other columns leave. not in Arrange: there the list
  may still have its old size on the screen, a changed column reports that one
  and the list returns to it }
procedure TdlgStrings.lvFoundResize(Sender: TObject);
begin
  lvFound.Columns[COL_TEXT].Width := Max(MulDiv(120, PixelsPerInch, 96), lvFound.ClientWidth -
    lvFound.Columns[0].Width - lvFound.Columns[COL_LENGTH].Width - lvFound.Columns[COL_CHARSET].Width);
end;

procedure TdlgStrings.Arrange;
var
  M, W, X, Y, H, RowTop: Integer;

  function Sc(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, PixelsPerInch, 96);
  end;

  procedure Put(ALabel, AControl: TControl; AWidth: Integer);
  var
    LabelHeight: Integer;
  begin
    AWidth := Min(AWidth, W);
    LabelHeight := lbCharset.Height + Sc(3);
    if (X > M) and (X + AWidth > M + W) then
    begin
      X := M;
      RowTop := Y + M;
    end;
    // a button stands beside the fields, alone in a line it has no label above
    if (ALabel = nil) and (X = M) then
      LabelHeight := 0;
    if ALabel <> nil then
      ALabel.SetBounds(X, RowTop, AWidth, ALabel.Height);
    AControl.SetBounds(X, RowTop + LabelHeight, AWidth, AControl.Height);
    Y := AControl.Top + AControl.Height;
    Inc(X, AWidth + M);
  end;

  procedure NewRow;
  begin
    X := M;
    RowTop := Y + M;
  end;

var
  More: Boolean;
begin
  if FArranging or (ClientWidth <= 0) then
    Exit;
  FArranging := True;
  DisableAlign;
  try
    M := Sc(8);
    W := Max(Sc(80), ClientWidth - 2 * M);
    X := M;
    Y := 0;
    RowTop := M;
    btnSearch.Height := cbCharset.Height + 2 * btnSearch.Inset;
    Put(lbCharset, cbCharset, Sc(190));
    Put(lbMinLength, edMinLength, Max(Sc(96), lbMinLength.Width));
    Put(lbRange, cbRange, Sc(140));
    Put(nil, btnSearch, Sc(92));
    if btnSearch.Left > M then
      btnSearch.Top := btnSearch.Top - btnSearch.Inset;
    NewRow;
    Dec(RowTop, M div 2);
    btnMore.SetBounds(M, RowTop, W, btnMore.Height);
    Y := btnMore.Top + btnMore.Height;
    More := btnMore.Expanded;
    lbChars.Visible := More;
    edChars.Visible := More;
    lbStartChars.Visible := More;
    edStartChars.Visible := More;
    if More then
    begin
      Dec(Y, M div 2);
      NewRow;
      Put(lbChars, edChars, W);
      Put(lbStartChars, edStartChars, W);
    end;
    // the filter and beside it, or below, the number
    H := Y + M;
    edFilter.SetBounds(M, H, IfThen(W >= Sc(340), Min(Sc(300), W div 2), W), edFilter.Height);
    Y := edFilter.Top + edFilter.Height;
    if edFilter.Width < W then
      lbCount.SetBounds(edFilter.Left + edFilter.Width + M,
        H + (edFilter.Height - lbCount.Height) div 2, W - edFilter.Width - M, lbCount.Height)
    else
    begin
      lbCount.SetBounds(M, Y + M div 2, W, lbCount.Height);
      Y := lbCount.Top + lbCount.Height;
    end;
    Inc(Y, M);
    if ibNotice.Visible then
    begin
      ibNotice.ActionWidth := IfThen(btnContinue.Visible, btnContinue.Width + M, 0);
      H := Max(ibNotice.NeededHeight(W), IfThen(btnContinue.Visible,
        btnContinue.Height + M, 0));
      ibNotice.SetBounds(M, Y, W, H);
      btnContinue.SetBounds(M + W - btnContinue.Width - M div 2,
        Y + (H - btnContinue.Height) div 2, btnContinue.Width, btnContinue.Height);
      Inc(Y, H + M);
    end;
    lvFound.SetBounds(M, Y, W, Max(Sc(80), ClientHeight - Y - M));
  finally
    EnableAlign;
    FArranging := False;
  end;
end;

procedure TdlgStrings.btnMoreClick(Sender: TObject);
begin
  btnMore.Expanded := not btnMore.Expanded;
  Arrange;
end;

procedure TdlgStrings.ShowError(const Msg: string);
begin
  ibNotice.Kind := ikWarning;
  ibNotice.Caption := Msg;
  ibNotice.Visible := True;
  btnContinue.Visible := False;
  Arrange;
end;

procedure TdlgStrings.UpdateNotice;
begin
  if FChanged then
  begin
    // going on would mix old and new positions
    ShowError(STR_DATACHANGED);
    Exit;
  end;
  ibNotice.Visible := FMore;
  btnContinue.Visible := FMore;
  if FMore then
  begin
    ibNotice.Kind := ikInfo;
    ibNotice.Caption := Format(STR_STOPPED, [CountText(Length(FFound))]);
  end;
  Arrange;
end;

procedure TdlgStrings.Clear;
begin
  FEditor := nil;
  FFound := nil;
  FMore := False;
  FChanged := False;
  UpdateRows;
  UpdateNotice;
end;

procedure TdlgStrings.FieldsToParams(out Params: TExtractParams);
begin
  Params := DefExtractParams;
  Params.Chars := edChars.Text;
  if Params.Chars = '' then
    Params.Chars := DEF_STRING_CHARS;
  Params.StartChars := edStartChars.Text;
  Params.MaxResults := MAX_FOUND;
  if not TryStrToInt(Trim(edMinLength.Text), Params.MinLength) or
    (Params.MinLength < 1) then
    raise Exception.Create(STR_BADLENGTH);
  case cbRange.ItemIndex of
    RANGE_CURSOR: Params.From := Host.CurrentEditor.GetCursorPos;
    RANGE_SELECTION:
      begin
        if Host.CurrentEditor.SelCount = 0 then
          raise Exception.Create(STR_NOSELECTION);
        Params.From := Min(Host.CurrentEditor.SelStart, Host.CurrentEditor.SelEnd);
        Params.Length := Host.CurrentEditor.SelCount;
      end;
  end;
end;

procedure TdlgStrings.ParamsToFields(const Params: TExtractParams);
begin
  edMinLength.Text := IntToStr(Params.MinLength);
  edChars.Text := Params.Chars;
  edStartChars.Text := Params.StartChars;
  cbRange.ItemIndex := RANGE_FILE;
end;

procedure TdlgStrings.ShowProgress(const Max, Current: Int64);
var
  Cancel: Boolean;
begin
  Cancel := False;
  // 100 is the end
  Host.ShowProgress(Self, Min(99, Current * 100 div Math.Max(1, Max)), Cancel);
  if Cancel then
    Abort;
end;

// EAbort: cancelled, Found has the ones until then
procedure TdlgStrings.RunSearch(const Params: TExtractParams; out Found: TFoundStrings);
var
  Cancel: Boolean;
begin
  FSearching := True;
  Screen.Cursor := crHourGlass;
  try
    ExtractEditorStrings(FEditor, Params, Found, ShowProgress);
  finally
    Screen.Cursor := crDefault;
    FSearching := False;
    Cancel := False;
    Host.ShowProgress(Self, 100, Cancel);
  end;
end;

procedure TdlgStrings.Search(const Params: TExtractParams);
var
  Cancelled: Boolean;
  Conv: Integer;
begin
  if FSearching then
    Exit;
  Clear;
  FEditor := Host.CurrentEditor;
  FParams := Params;
  FParams.MaxText := MAX_KEPT;
  FParams.Sort := False;
  Conv := EditorCharset(FEditor);
  FParams.Charset := StringCharset(CHARSETS[cbCharset.ItemIndex], Conv);
  if Params.Sort then
    FSortColumn := COL_TEXT
  else
    FSortColumn := 0;
  FSortDown := False;
  Cancelled := False;
  try
    RunSearch(FParams, FFound);
  except
    on EAbort do
      Cancelled := True;
  end;
  FMore := not Cancelled and (Length(FFound) >= FParams.MaxResults);
  edFilter.Text := '';
  UpdateRows;
  UpdateNotice;
  if Cancelled then
    ShowError(STR_CANCELLED);
end;

procedure TdlgStrings.SearchOn;
var
  P: TExtractParams;
  Found: TFoundStrings;
  Next: Int64;
  Cancelled: Boolean;
begin
  if FSearching or not FMore or (FEditor = nil) then
    Exit;
  P := FParams;
  Next := FFound[High(FFound)].Offset + FFound[High(FFound)].Length;
  if P.Length >= 0 then
    P.Length := Max(0, P.From + P.Length - Next);
  P.From := Next;
  Cancelled := False;
  try
    RunSearch(P, Found);
  except
    on EAbort do
      Cancelled := True;
  end;
  FMore := not Cancelled and (Length(Found) >= P.MaxResults);
  Insert(Found, FFound, Length(FFound));
  UpdateRows;
  UpdateNotice;
  if Cancelled then
    ShowError(STR_CANCELLED);
end;

procedure TdlgStrings.btnSearchClick(Sender: TObject);
var
  P: TExtractParams;
begin
  if FSearching or (Host = nil) then
    Exit;
  if Host.CurrentEditor = nil then
  begin
    ShowError(STR_NOFILE);
    Exit;
  end;
  try
    FieldsToParams(P);
    MacroCheckCurrentEditor;
    Search(P);
  except
    // a wrong field: nothing was searched
    on E: Exception do
    begin
      ShowError(E.Message);
      Exit;
    end;
  end;
  AddMacroLine(Format('!CMD.%s %s, %d, %s, %s, %d, %d', [CMD_STRINGS,
    EscapeMacroParam(CHARSETS[cbCharset.ItemIndex]), P.MinLength,
    EscapeMacroParam(P.Chars), EscapeMacroParam(P.StartChars), P.From, P.Length]));
end;

procedure TdlgStrings.btnContinueClick(Sender: TObject);
begin
  SearchOn;
end;

procedure TdlgStrings.FieldKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and not ((Sender is TTHComboBox) and
    TTHComboBox(Sender).DroppedDown) then
  begin
    Key := 0;
    btnSearchClick(nil);
  end;
end;

procedure TdlgStrings.edFilterChange(Sender: TObject);
begin
  // shortly after the last key, not on every one
  tmFilter.Enabled := False;
  tmFilter.Enabled := True;
end;

procedure TdlgStrings.tmFilterTimer(Sender: TObject);
begin
  UpdateRows;
end;

procedure TdlgStrings.edFilterKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key <> VK_RETURN) and (Key <> VK_DOWN) then
    Exit;
  Key := 0;
  if tmFilter.Enabled then
    UpdateRows;
  if FRows = nil then
    Exit;
  lvFound.SetFocus;
  if lvFound.ItemIndex < 0 then
    lvFound.ItemIndex := 0;
end;

procedure TdlgStrings.UpdateRows;
var
  i, n: Integer;
  Filter: WideString;
  S: string;
  Cr: TCursor;

  function Fits(const F: TFoundString): Boolean;
  begin
    Result := (Filter = '') or (Pos(Filter, WideUpperCase(F.Text)) > 0) or
      F.Cut and (FEditor <> nil) and EditorStringContains(FEditor, FParams, F, Filter);
  end;

begin
  tmFilter.Enabled := False;
  Filter := WideUpperCase(UTF8Decode(edFilter.Text));
  SetLength(FRows, Length(FFound));
  n := 0;
  Cr := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    for i := 0 to High(FFound) do
      if Fits(FFound[i]) then
      begin
        FRows[n] := i;
        Inc(n);
      end;
  finally
    Screen.Cursor := Cr;
  end;
  SetLength(FRows, n);
  SortRows;
  lvFound.Columns[COL_CHARSET].Width := IfThen(FParams.Charset = CS_ASCII_UTF16,
    MulDiv(90, PixelsPerInch, 96), 0);
  // 0 first: the lcl keeps the last row it was asked for
  lvFound.Items.Count := 0;
  lvFound.Items.Count := n;
  if lvFound.HandleAllocated then
  begin
    // nothing of the rows before stays selected
    ListView_SetItemState(lvFound.Handle, -1, 0, LVIS_SELECTED or LVIS_FOCUSED);
    lvFound.Invalidate;
  end;
  if FEditor = nil then
    S := ''
  else if Filter = '' then
    S := Format(STR_FOUND, [CountText(n)])
  else
    S := Format(STR_FOUND_OF, [CountText(n), CountText(Length(FFound))]);
  if (FEditor <> nil) and ((FParams.From > 0) or (FParams.Length >= 0)) then
    S := Format(STR_FOUND_IN, [S, Number2String(FParams.From),
      Number2String(Max(FParams.From, IfThen(FParams.Length >= 0,
      Min(FEditor.DataSize, FParams.From + FParams.Length), FEditor.DataSize) - 1))]);
  lbCount.Caption := S;
end;

procedure TdlgStrings.SortRows;

  function Compare(A, B: Integer): Integer;
  begin
    case FSortColumn of
      COL_LENGTH: Result := CompareValue(FFound[A].Length, FFound[B].Length);
      COL_CHARSET: Result := Ord(FFound[A].Wide) - Ord(FFound[B].Wide);
      COL_TEXT: Result := WideCompareText(FFound[A].Text, FFound[B].Text);
    else
      Result := 0;
    end;
    // FFound is in the order of the positions
    if Result = 0 then
      Result := A - B;
    if FSortDown then
      Result := -Result;
  end;

  procedure Sort(L, R: Integer);
  var
    i, k, P, T: Integer;
  begin
    while L < R do
    begin
      i := L;
      k := R;
      P := FRows[(L + R) div 2];
      repeat
        while Compare(FRows[i], P) < 0 do Inc(i);
        while Compare(FRows[k], P) > 0 do Dec(k);
        if i <= k then
        begin
          T := FRows[i];
          FRows[i] := FRows[k];
          FRows[k] := T;
          Inc(i);
          Dec(k);
        end;
      until i > k;
      if L < k then
        Sort(L, k);
      L := i;
    end;
  end;

begin
  if (FSortColumn <> 0) or FSortDown then
    Sort(0, High(FRows));
end;

procedure TdlgStrings.lvFoundColumnClick(Sender: TObject; Column: TListColumn);
begin
  FSortDown := (Column.Index = FSortColumn) and not FSortDown;
  FSortColumn := Column.Index;
  UpdateRows;
end;

procedure TdlgStrings.lvFoundData(Sender: TObject; Item: TListItem);
begin
  if (Item.Index < 0) or (Item.Index > High(FRows)) then
    Exit;
  with FFound[FRows[Item.Index]] do
  begin
    Item.Caption := Number2String(Offset);
    Item.SubItems.Add(Number2String(Length));
    Item.SubItems.Add(IfThen(Wide, STR_UTF16, STR_ASCII));
    Item.SubItems.Add(UTF8Encode(Copy(Text, 1, MAX_SHOWN)));
  end;
end;

procedure TdlgStrings.lvFoundSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  if Selected and (Item <> nil) and (lvFound.SelCount = 1) then
    SelectText(Item.Index, False);
end;

// again on the same row, the cursor may be somewhere else now
procedure TdlgStrings.lvFoundClick(Sender: TObject);
begin
  if lvFound.SelCount = 1 then
    SelectText(lvFound.ItemIndex, False);
end;

procedure TdlgStrings.lvFoundDblClick(Sender: TObject);
begin
  SelectText(lvFound.ItemIndex, True);
end;

procedure TdlgStrings.lvFoundKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    SelectText(lvFound.ItemIndex, True);
  end
  else if (Key = Ord('A')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    lvFound.SelectAll;
  end;
end;

procedure TdlgStrings.SelectText(Row: Integer; Focus: Boolean);
var
  i: Integer;
  F: TFoundString;
begin
  if (Host = nil) or (FEditor = nil) or (Row < 0) or (Row > High(FRows)) then
    Exit;
  F := FFound[FRows[Row]];
  if F.Offset + F.Length > FEditor.DataSize then
  begin
    ShowError(STR_OUTSIDE);
    Exit;
  end;
  if Focus or (Host.CurrentEditor <> FEditor) then
  begin
    for i := 0 to Host.EditorCount - 1 do
      if Host.EditorAt(i) = FEditor then
        Host.ActivateEditor(i);
    // the arrow keys go on in the list
    if not Focus and lvFound.CanFocus then
      lvFound.SetFocus;
  end;
  FEditor.SelStart := F.Offset;
  FEditor.SelCount := F.Length;
  FEditor.CenterCursorPosition;
end;

function TdlgStrings.WholeText(const F: TFoundString): string;
begin
  if F.Cut and (FEditor <> nil) then
    Result := UTF8Encode(ReadEditorString(FEditor, FParams, F))
  else
    Result := UTF8Encode(F.Text);
end;

function TdlgStrings.RowText(const F: TFoundString): string;
begin
  Result := Number2String(F.Offset) + #9 + Number2String(F.Length) + #9 + WholeText(F);
end;

function TdlgStrings.SelectedRows: TFoundStrings;
var
  i, n: Integer;
begin
  Result := nil;
  SetLength(Result, lvFound.SelCount);
  n := 0;
  i := -1;
  while n < Length(Result) do
  begin
    i := ListView_GetNextItem(lvFound.Handle, i, LVNI_SELECTED);
    if (i < 0) or (i > High(FRows)) then
      Break;
    Result[n] := FFound[FRows[i]];
    Inc(n);
  end;
  SetLength(Result, n);
end;

procedure TdlgStrings.pmFoundPopup(Sender: TObject);
begin
  miCopyText.Enabled := lvFound.SelCount > 0;
  miCopyRows.Enabled := miCopyText.Enabled;
  miAddPositions.Enabled := miCopyText.Enabled;
  miSave.Enabled := FRows <> nil;
end;

procedure TdlgStrings.miCopyTextClick(Sender: TObject);
var
  L: TStringList;
  F: TFoundString;
begin
  L := TStringList.Create;
  try
    for F in SelectedRows do
      L.Add(WholeText(F));
    if L.Count = 1 then
      SetClipText(L[0])
    else if L.Count > 1 then
      SetClipText(L.Text);
  finally
    L.Free;
  end;
end;

procedure TdlgStrings.miCopyRowsClick(Sender: TObject);
var
  L: TStringList;
  F: TFoundString;
begin
  L := TStringList.Create;
  try
    for F in SelectedRows do
      L.Add(RowText(F));
    if L.Count > 0 then
      SetClipText(L.Text);
  finally
    L.Free;
  end;
end;

procedure TdlgStrings.miSaveClick(Sender: TObject);
const
  BOM: array[0..2] of Byte = ($EF, $BB, $BF);
var
  FileName: string;
  L: TStringList;
  Save: TGateSave;
  i: Integer;
begin
  if not Host.AskSaveName(STR_SAVE, STR_SAVE_FILTER, 'txt', FileName) then
    Exit;
  Save := nil;
  L := TStringList.Create;
  try
    L.Add(STR_COLUMNS);
    for i := 0 to High(FRows) do
      L.Add(RowText(FFound[FRows[i]]));
    Save := TGateSave.Create(FileName);
    Save.Stream.WriteBuffer(BOM, SizeOf(BOM));
    L.SaveToStream(Save.Stream);
    Save.Commit('');
  finally
    Save.Free;
    L.Free;
  end;
end;

procedure TdlgStrings.miAddPositionsClick(Sender: TObject);
var
  Found: TFoundStrings;
  Offsets, Lengths: array of Int64;
  i: Integer;
begin
  Found := SelectedRows;
  SetLength(Offsets, Length(Found));
  SetLength(Lengths, Length(Found));
  for i := 0 to High(Found) do
  begin
    Offsets[i] := Found[i].Offset;
    Lengths[i] := Found[i].Length;
  end;
  Host.AddPositions(FEditor, Offsets, Lengths);
end;

initialization
  CmdAddMenu(CMD_STRINGS, 'edit', 'Shows or hides the window that finds texts in the ' +
    'data; with parameters it searches at once.', 'ui,read-editor');
  RegisterModule(TStringsWindow);

end.
