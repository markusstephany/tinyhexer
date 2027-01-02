(*
  Tiny Hexer - the file map: the data of the current file as a picture
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit ffmFileMap;

{$mode delphi}

interface

uses
  Classes, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls, ActnList, THFields, THPanels,
  THButtons, CalcEditWithButton, THHexEditor, THHexEditorEx, THDataTypes, uFileMap, uFileMapView, uModules, uMTHForm, uMacro;

type
  // of one editor, as long as it is open
  PMapRows = ^TMapRows;
  TMapRows = record
    Editor: TObject;
    PerRow: Integer;         // 0: as it fits
    Start: Int64;
  end;

  TfmFileMap = class(TMTHForm)
    pnBar: TPanel;
    ToolBar1: TToolBar;
    btnRecalc: TToolButton;
    btnShowAll: TToolButton;
    btnSep1: TToolButton;
    btnSavePng: TToolButton;
    btnCopy: TToolButton;
    cbOrder: TTHComboBox;
    cbColors: TTHComboBox;
    pnType: TPanel;
    cbType: TTHComboBox;
    ckBigEndian: TCheckBox;
    pnPerRow: TPanel;
    lbPerRow: TLabel;
    edPerRow: TCalcEditWithButton;
    pnStart: TPanel;
    lbStart: TLabel;
    edStart: TCalcEditWithButton;
    btnStartAtCursor: TTHButton;
    ibNotice: TTHInfoBar;
    esEmpty: TTHEmptyState;
    ActionList1: TActionList;
    acRecalc: TAction;
    acShowAll: TAction;
    acSavePng: TAction;
    acCopy: TAction;
    acStartAtCursor: TAction;
    tmWork: TTimer;
    tmStart: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormHide(Sender: TObject);
    procedure acRecalcExecute(Sender: TObject);
    procedure acRecalcUpdate(Sender: TObject);
    procedure acShowAllExecute(Sender: TObject);
    procedure acShowAllUpdate(Sender: TObject);
    procedure acSavePngExecute(Sender: TObject);
    procedure acCopyExecute(Sender: TObject);
    procedure PictureUpdate(Sender: TObject);
    procedure cbOrderChange(Sender: TObject);
    procedure cbColorsChange(Sender: TObject);
    procedure cbTypeChange(Sender: TObject);
    procedure edRowsChange(Sender: TObject);
    procedure btnStartAtCursorClick(Sender: TObject);
    procedure acStartAtCursorUpdate(Sender: TObject);
    procedure acStartAtCursorExecute(Sender: TObject);
    procedure pnBarResize(Sender: TObject);
    procedure tmWorkTimer(Sender: TObject);
    procedure tmStartTimer(Sender: TObject);
  private
    FView: TFileMapView;
    FLegend: TMapLegend;
    FEditor: TTHHexEditorEx;
    // the part shown; length -1: all, also when the data grow
    FFirst, FLength: Int64;
    // pixels of a value with a fixed length of the rows, 0: as it fits
    FZoom: Integer;
    FLoading: Boolean;
    procedure ShowRows;
    // they have been set from outside
    procedure RowsSet(E: TObject);
    // where the picture begins
    function RowsStart: Int64;
    // 0: as it fits
    function PerRow: Integer;
    function UnitSize: Integer;
    procedure ArrangeFields;
    function SelectedType: TDataType;
    procedure ViewRange(Sender: TObject);
    procedure Start;
    procedure StartSoon;
    procedure Finish;
    function NewLayout: TMapLayout;
    procedure ShowEditorRange;
    procedure ShowNotice(Value: Boolean);
    procedure PlaceNotice;
    procedure ViewResize(Sender: TObject);
    procedure ViewPick(Sender: TObject; Anchor, Cell: Integer; Released: Boolean);
    procedure ViewZoom(Sender: TObject; Cell: Integer; ZoomIn: Boolean);
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
  protected
    function StateName: string; override;
    procedure ThemeChanged; override;
  public
    procedure LoadValues; override;
    procedure SaveValues; override;
    destructor Destroy; override;
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
    property View: TFileMapView read FView;
    // of the picture
    property Editor: TTHHexEditorEx read FEditor;
  end;

  TFileMapWindow = class(TModule)
  public
    class function Name: string; override;
    procedure Stop; override;
    procedure LoadSettings; override;
    procedure SaveSettings; override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
    procedure AddMenus(const Host: IModuleHost); override;
    { FileMap: the values of a row and the start, "640,16" }
    function HasFileProp(const PropName: string): Boolean; override;
    function FileProp(const PropName: string; Editor: TCustomTHHexEditor): string; override;
    function SetFileProp(const PropName: string; Editor: TCustomTHHexEditor;
      const Value: string): Boolean; override;
  end;

implementation

uses
  Windows, SysUtils, Math, THClipGate, THFileGate, uCmdActions, uCmdSpec, uPersistence, uUtils, uDataConv;

{$R *.lfm}

const
  CMD_FILEMAP = 'ToolsFileMap';
  SECTION = 'FileMap';
  // the program goes on after so many milliseconds
  WORK_TIME = 20;
  WORK_BYTES = 1 shl 20;

resourcestring
  STR_FILEMAP = 'File map';
  STR_FILEMAP_HINT = 'Show/hide the window that shows the data as a picture';
  STR_MAP_NOFILE = 'No file is open.';
  STR_MAP_EMPTY = 'The file is empty.';
  STR_MAP_PERROW_BYTES = 'Bytes per row';
  STR_MAP_PERROW_VALUES = 'Values per row';
  STR_MAP_LONGROW = 'A row has at most %s values.';
  STR_MAP_BEHIND = 'The start is behind the end of the data.';
  STR_MAP_CUT = 'Only %s values are shown. "Start" leads to the others.';
  STR_MAP_SAVE = 'Save the picture';
  STR_MAP_SAVE_FILTER = 'PNG files|*.png|All files|*.*';

var
  Host: IModuleHost = nil;
  fmFileMap: TfmFileMap = nil;
  // of the open files, also without the window
  MapRows: array of TMapRows;

// only until the next call
function RowsOf(E: TObject): PMapRows;
var
  i: Integer;
begin
  i := High(MapRows);
  while (i >= 0) and (MapRows[i].Editor <> E) do
    Dec(i);
  if i < 0 then
  begin
    i := Length(MapRows);
    SetLength(MapRows, i + 1);
    MapRows[i] := Default(TMapRows);
    MapRows[i].Editor := E;
  end;
  Result := @MapRows[i];
end;

procedure ForgetRows(E: TObject);
var
  i: Integer;
begin
  for i := High(MapRows) downto 0 do
    if MapRows[i].Editor = E then
      Delete(MapRows, i, 1);
end;

{ TFileMapWindow }

class function TFileMapWindow.Name: string;
begin
  Result := 'filemap';
end;

procedure TFileMapWindow.Stop;
begin
  if TfmFileMap.IsMade then
  begin
    fmFileMap.tmWork.Enabled := False;
    fmFileMap.tmStart.Enabled := False;
  end;
  Host := nil;
end;

procedure TFileMapWindow.LoadSettings;
begin
  if TfmFileMap.IsMade then
    fmFileMap.LoadValues;
end;

procedure TFileMapWindow.SaveSettings;
begin
  if TfmFileMap.IsMade then
    fmFileMap.SaveValues;
end;

procedure TFileMapWindow.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  if AEvent = meEditorClose then
    ForgetRows(Editor);
  if TfmFileMap.IsMade then
    fmFileMap.Event(AEvent, Editor);
end;

function TFileMapWindow.HasFileProp(const PropName: string): Boolean;
begin
  Result := SameText(PropName, 'FileMap');
end;

function TFileMapWindow.FileProp(const PropName: string; Editor: TCustomTHHexEditor): string;
begin
  with RowsOf(Editor)^ do
    if (PerRow = 0) and (Start = 0) then
      Result := ''
    else
      Result := IntToStr(Min(PerRow, MAX_PER_ROW)) + ',' + IntToStr(Start);
end;

function TFileMapWindow.SetFileProp(const PropName: string; Editor: TCustomTHHexEditor;
  const Value: string): Boolean;
var
  Parts: TStringArray;
  n: Integer;
  First: Int64;
begin
  n := 0;
  First := 0;
  if Value <> '' then
  begin
    Parts := Value.Split([',']);
    if (Length(Parts) <> 2) or not TryStrToInt(Parts[0], n) or
      not TryStrToInt64(Parts[1], First) or (n < 0) or (n > MAX_PER_ROW) or (First < 0) then
      Exit(False);
  end;
  with RowsOf(Editor)^ do
  begin
    PerRow := n;
    Start := First;
  end;
  if TfmFileMap.IsMade then
    fmFileMap.RowsSet(Editor);
  Result := True;
end;

procedure TFileMapWindow.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
  Win: TToolWindow;
begin
  ffmFileMap.Host := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_FILEMAP;
  Cmd.Caption := STR_FILEMAP;
  Cmd.Hint := STR_FILEMAP_HINT;
  Cmd.Beside := 'ToolsStructureViewer';
  Cmd.Place := mpBelow;
  Win := Default(TToolWindow);
  Win.Key := TfmFileMap.ClassName;
  Win.Section := SECTION;
  Win.Shown := 'Visible';
  Win.ValueSection := SECTION;
  Win.Values := 'Order Colors BE Type';
  Win.IsForm := TfmFileMap.IsMade;
  Win.GetForm := TfmFileMap.GetWindow;
  Host.AddWindow(Cmd, Win);
end;

{ TfmFileMap }

class function TfmFileMap.IsMade: Boolean;
begin
  Result := Assigned(fmFileMap);
end;

class procedure TfmFileMap.GetWindow(var F: TForm);
begin
  if fmFileMap = nil then
    fmFileMap := TfmFileMap.Create(Application);
  F := fmFileMap;
end;

destructor TfmFileMap.Destroy;
begin
  inherited;
  if fmFileMap = Self then
    fmFileMap := nil;
end;

function TfmFileMap.StateName: string;
begin
  Result := ClassName;
end;

procedure TfmFileMap.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  CmdMissingActions(ActionList1, 'FileMap');
  NoMacros(ActionList1);
  ToolBar1.Images := _MainImageList;
  ToolBar1.DisabledImages := _MainDisabledImageList;
  FLegend := TMapLegend.Create(Self);
  FLegend.Align := alBottom;
  FLegend.Parent := Self;
  FView := TFileMapView.Create(Self);
  FView.Align := alClient;
  FView.OnPick := ViewPick;
  FView.OnZoom := ViewZoom;
  FView.OnResize := ViewResize;
  FView.OnRange := ViewRange;
  FView.Parent := Self;
  FView.TabOrder := 3;
  for i := 0 to DataTypeCount - 1 do
    if DataTypes(i).Kind <> nkNone then
      cbType.Items.AddObject(DataTypes(i).Name, DataTypes(i));
  FLength := -1;
  LoadValues;
  Start;
end;

procedure TfmFileMap.LoadValues;
begin
  cbOrder.ItemIndex := EnsureRange(LoadOptionInt(SECTION, 'Order', 0), 0, 1);
  cbColors.ItemIndex := EnsureRange(LoadOptionInt(SECTION, 'Colors', 0), 0, 2);
  FLoading := True;
  try
    ckBigEndian.Checked := LoadOptionInt(SECTION, 'BE', 0) <> 0;
    // an unknown type gives the first one
    cbType.ItemIndex := Max(cbType.Items.IndexOfObject(FindDataType(LoadConfigString(nil,
      'Type', '', SECTION))), 0);
  finally
    FLoading := False;
  end;
  cbColorsChange(nil);
  ArrangeFields;
  if FView.Calc <> nil then
    StartSoon;
end;

procedure TfmFileMap.SaveValues;
begin
  SaveOptionInt(SECTION, 'Order', cbOrder.ItemIndex);
  SaveOptionInt(SECTION, 'Colors', cbColors.ItemIndex);
  SaveOptionInt(SECTION, 'BE', Ord(ckBigEndian.Checked));
  SaveConfigString(nil, 'Type', SelectedType.Id, SECTION);
end;

procedure TfmFileMap.FormShow(Sender: TObject);
begin
  FLegend.Arrange;
  StartSoon;
end;

procedure TfmFileMap.FormHide(Sender: TObject);
begin
  SaveValues;
end;

procedure TfmFileMap.ThemeChanged;
begin
  inherited;
  if FView <> nil then
    FView.Recolor;
end;

procedure TfmFileMap.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  case AEvent of
    meEditorClose:
    begin
      if Editor = FEditor then
      begin
        FEditor := nil;
        FView.SetCalc(nil);
        // the one that comes to the front then
        StartSoon;
      end;
    end;
    meEditorActivated, meEditorOpened, meLoadSave:
      if (Host.CurrentEditor <> FEditor) or (FEditor <> nil) and
        ((FView.Calc = nil) or (FView.Calc.Size <> FEditor.DataSize)) then
        StartSoon;
    meEditorChanged:
      if (Editor = FEditor) and (FEditor <> nil) then
        if FView.Calc = nil then
          StartSoon
        else
          ShowNotice(True);
    meSelectionChanged:
      if Editor = FEditor then
      begin
        ShowEditorRange;
        if (FEditor <> nil) and (FView.Calc <> nil) then
          FView.ShowCell(FView.Calc.Layout.CellOf(FEditor.GetCursorPos));
      end;
  end;
end;

procedure TfmFileMap.StartSoon;
begin
  tmStart.Enabled := False;
  tmStart.Enabled := Host <> nil;
end;

procedure TfmFileMap.tmStartTimer(Sender: TObject);
begin
  tmStart.Enabled := False;
  // it starts again when it is shown
  if IsVisible then
    Start;
end;

function TfmFileMap.NewLayout: TMapLayout;
var
  Size, Start: Int64;
begin
  Size := FEditor.DataSize;
  Start := RowsStart;
  // without the scroll bars, they depend on it
  if PerRow > 0 then
  begin
    Result.InitRows(PerRow, UnitSize, FView.Width, FView.Height, FZoom, Start, Size - Start);
    Exit;
  end;
  if (FLength < 0) or (FFirst >= Size) or (FFirst < Start) then
  begin
    FFirst := Start;
    FLength := -1;
  end;
  Result.Init(TMapOrder(cbOrder.ItemIndex), FView.Width, FView.Height, FFirst,
    IfThen(FLength < 0, Size - FFirst, Min(FLength, Size - FFirst)), Start);
end;

function TfmFileMap.RowsStart: Int64;
begin
  Result := 0;
  if (cbOrder.ItemIndex = Ord(moRows)) and (FEditor <> nil) then
    Result := RowsOf(FEditor)^.Start;
end;

function TfmFileMap.PerRow: Integer;
begin
  Result := 0;
  if (cbOrder.ItemIndex = Ord(moRows)) and (FEditor <> nil) then
    Result := RowsOf(FEditor)^.PerRow;
end;

function TfmFileMap.UnitSize: Integer;
begin
  Result := 1;
  if FView.Colors = mcValue then
    Result := SelectedType.Size;
end;

// the fields show what belongs to the editor
procedure TfmFileMap.ShowRows;
begin
  FLoading := True;
  try
    edPerRow.Enabled := FEditor <> nil;
    edStart.Enabled := FEditor <> nil;
    btnStartAtCursor.Enabled := FEditor <> nil;
    if PerRow > 0 then
      edPerRow.Value := PerRow
    else
      edPerRow.Text := '';
    edStart.Value := RowsStart;
  finally
    FLoading := False;
  end;
end;

procedure TfmFileMap.RowsSet(E: TObject);
begin
  // another one shows its own when it comes to the front
  if E <> FEditor then
    Exit;
  FLength := -1;
  FView.ScrollTo(0, 0);
  ShowRows;
  StartSoon;
end;

procedure TfmFileMap.ArrangeFields;
begin
  if FView.Colors = mcValue then
    lbPerRow.Caption := STR_MAP_PERROW_VALUES
  else
    lbPerRow.Caption := STR_MAP_PERROW_BYTES;
  pnType.Visible := FView.Colors = mcValue;
  pnPerRow.Visible := cbOrder.ItemIndex = Ord(moRows);
  pnStart.Visible := pnPerRow.Visible;
  pnBarResize(nil);
end;

// side by side, the next row only if the window is too narrow
procedure TfmFileMap.pnBarResize(Sender: TObject);
var
  Items: array[0..5] of TControl;
  Gap, X, Y, H, i, First: Integer;

  procedure EndRow(ALast: Integer);
  var
    k: Integer;
  begin
    for k := First to ALast do
      if Items[k].Visible then
        Items[k].Top := Y + (H - Items[k].Height) div 2;
    Inc(Y, H + Gap);
    First := ALast + 1;
    X := Gap;
    H := 0;
  end;

begin
  Items[0] := ToolBar1;
  Items[1] := cbOrder;
  Items[2] := cbColors;
  Items[3] := pnType;
  Items[4] := pnPerRow;
  Items[5] := pnStart;
  Gap := MulDiv(6, PixelsPerInch, 96);
  X := Gap;
  Y := Gap;
  H := 0;
  First := 0;
  for i := 0 to High(Items) do
    if Items[i].Visible then
    begin
      if (H > 0) and (X + Items[i].Width > pnBar.ClientWidth) then
        EndRow(i - 1);
      Items[i].Left := X;
      Inc(X, Items[i].Width + Gap * 2);
      H := Max(H, Items[i].Height);
    end;
  EndRow(High(Items));
  pnBar.Height := Y;
end;

procedure TfmFileMap.edRowsChange(Sender: TObject);
var
  n, First: Int64;
begin
  if FLoading or (FEditor = nil) then
    Exit;
  // a number only begun, like 0x: the picture stays
  if (edPerRow.Text <> '') and not edPerRow.IsValidInput or
    (edStart.Text <> '') and not edStart.IsValidInput then
    Exit;
  n := 0;
  if edPerRow.Text <> '' then
    n := EnsureRange(edPerRow.Value, 0, MAX_PER_ROW + 1);
  First := 0;
  if edStart.Text <> '' then
    First := Max(edStart.Value, 0);
  with RowsOf(FEditor)^ do
  begin
    PerRow := n;
    Start := First;
  end;
  FLength := -1;
  StartSoon;
end;

procedure TfmFileMap.btnStartAtCursorClick(Sender: TObject);
begin
  acStartAtCursor.Update;
  acStartAtCursor.Execute;
end;

procedure TfmFileMap.acStartAtCursorUpdate(Sender: TObject);
begin
  acStartAtCursor.Enabled := (FEditor <> nil) and (Host <> nil) and (FEditor = Host.CurrentEditor) and
    (cbOrder.ItemIndex = Ord(moRows)) and (FEditor.DataSize > 0);
end;

procedure TfmFileMap.acStartAtCursorExecute(Sender: TObject);
var
  Pos: Int64;
begin
  Pos := FEditor.GetCursorPos;
  if FEditor.SelCount > 0 then
    Pos := Min(FEditor.SelStart, FEditor.SelEnd);
  RowsOf(FEditor)^.Start := Pos;
  FLength := -1;
  FView.ScrollTo(0, 0);
  ShowRows;
  Start;
end;

procedure TfmFileMap.Start;
var
  E: TTHHexEditorEx;
  T: TDataType;
  L: TMapLayout;
  Problem, Note: string;
begin
  tmStart.Enabled := False;
  tmWork.Enabled := False;
  E := nil;
  if Host <> nil then
    E := Host.CurrentEditor;
  if E <> FEditor then
  begin
    FLength := -1;
    FZoom := 0;
    FView.ScrollTo(0, 0);
    FEditor := E;
    ShowRows;
  end;
  ShowNotice(False);
  Problem := '';
  Note := '';
  if E = nil then
    Problem := STR_MAP_NOFILE
  else if E.DataSize = 0 then
    Problem := STR_MAP_EMPTY
  else if PerRow > MAX_PER_ROW then
    Problem := Format(STR_MAP_LONGROW, [Number2String(MAX_PER_ROW)])
  else if RowsStart >= E.DataSize then
    Problem := STR_MAP_BEHIND;
  if Problem = '' then
  begin
    T := nil;
    if FView.Colors = mcValue then
      T := SelectedType;
    L := NewLayout;
    FView.SetCalc(TMapCalc.Create(L, E.DataSize, T, ckBigEndian.Checked));
    if (L.PerRow > 0) and (L.First + L.Length < E.DataSize) then
      Note := Format(STR_MAP_CUT, [Number2String(L.Count)]);
    ShowEditorRange;
    tmWork.Enabled := True;
  end
  else
  begin
    FView.SetCalc(nil);
    esEmpty.Caption := Problem;
  end;
  FLegend.Note := Note;
  FView.Visible := FView.Calc <> nil;
  FLegend.Visible := FView.Visible;
  esEmpty.Visible := not FView.Visible;
end;

procedure TfmFileMap.tmWorkTimer(Sender: TObject);
var
  T: QWord;
  More: Boolean;
begin
  if (FEditor = nil) or (FView.Calc = nil) then
  begin
    tmWork.Enabled := False;
    Exit;
  end;
  // the data have been changed meanwhile
  if FEditor.DataSize <> FView.Calc.Size then
  begin
    Start;
    Exit;
  end;
  T := GetTickCount64;
  repeat
    More := FView.Calc.Step(FEditor.GetFastPointer(0, FView.Calc.Size), WORK_BYTES);
  until not More or (GetTickCount64 - T >= WORK_TIME);
  tmWork.Enabled := More;
  FView.CellsReady;
end;

// the picture of the editor in front, ready
procedure TfmFileMap.Finish;
begin
  // hidden it is not made again by the timer
  if tmStart.Enabled or (Host <> nil) and (Host.CurrentEditor <> FEditor) then
    Start;
  while tmWork.Enabled do
    tmWorkTimer(nil);
end;

procedure TfmFileMap.ShowNotice(Value: Boolean);
begin
  if ibNotice.Visible = Value then
    Exit;
  PlaceNotice;
  ibNotice.Visible := Value;
end;

// over the picture: beside it, it would take room and the picture had to be made again
procedure TfmFileMap.PlaceNotice;
var
  M, W: Integer;
begin
  M := MulDiv(6, PixelsPerInch, 96);
  W := Max(FView.Width - 2 * M, 1);
  ibNotice.SetBounds(FView.Left + M, FView.Top + M, W, ibNotice.NeededHeight(W));
  ibNotice.BringToFront;
end;

procedure TfmFileMap.ShowEditorRange;
var
  A, B: Int64;
begin
  if (FEditor = nil) or (FView.Calc = nil) then
    Exit;
  if FEditor.SelCount > 0 then
  begin
    A := FEditor.SelStart;
    B := FEditor.SelEnd;
    FView.ShowRange(Min(A, B), Max(A, B), True);
  end
  else
  begin
    A := FEditor.GetCursorPos;
    FView.ShowRange(A, A, False);
  end;
end;

// the cells can stay if only their size on the screen changes
procedure TfmFileMap.ViewResize(Sender: TObject);
var
  L: TMapLayout;
begin
  PlaceNotice;
  if (FEditor = nil) or (FView.Calc = nil) or (RowsStart >= FEditor.DataSize) then
    Exit;
  L := NewLayout;
  if (L.Cols = FView.Calc.Layout.Cols) and (L.Rows = FView.Calc.Layout.Rows) then
    FView.SetScale(L.Scale)
  else
    StartSoon;
end;

procedure TfmFileMap.ViewPick(Sender: TObject; Anchor, Cell: Integer; Released: Boolean);
var
  First, Last: Int64;
begin
  if (FEditor = nil) or (Host = nil) or (FEditor <> Host.CurrentEditor) then
    Exit;
  First := FView.Calc.Layout.CellStart(Min(Anchor, Cell));
  Last := FView.Calc.Layout.CellStart(Max(Anchor, Cell) + 1) - 1;
  // the data have become shorter
  if First >= FEditor.DataSize then
    Exit;
  if not Released then
  begin
    FEditor.SelStart := First;
    if Anchor <> Cell then
      FEditor.SelEnd := Min(Last, FEditor.DataSize - 1);
  end;
  if Released or (Anchor = Cell) then
    FEditor.CenterCursorPosition;
end;

// the byte at the mouse stays at its place in the picture, as far as possible
procedure TfmFileMap.ViewZoom(Sender: TObject; Cell: Integer; ZoomIn: Boolean);
var
  L: TMapLayout;
  Len, Size: Int64;
begin
  if FEditor = nil then
    Exit;
  L := FView.Calc.Layout;
  if L.PerRow > 0 then
  begin
    if ZoomIn then
      FZoom := Min(L.Scale * 2, MAX_SCALE)
    else
      FZoom := Max(L.Scale div 2, 1);
    FView.ZoomTo(FZoom, Cell);
    Exit;
  end;
  Size := FEditor.DataSize - RowsStart;
  if ZoomIn then
  begin
    if L.IsFinest then
      Exit;
    Len := L.Length div 2;
  end
  else
  begin
    if FLength < 0 then
      Exit;
    Len := L.Length * 2;
  end;
  if Len >= Size then
    FLength := -1
  else
  begin
    FFirst := EnsureRange(L.ZoomFirst(Cell, FView.Width, FView.Height, Len), RowsStart,
      FEditor.DataSize - Len);
    FLength := Len;
  end;
  Start;
end;

procedure TfmFileMap.cbOrderChange(Sender: TObject);
begin
  ArrangeFields;
  ShowRows;
  Start;
end;

procedure TfmFileMap.cbColorsChange(Sender: TObject);
begin
  FView.Colors := TMapColors(cbColors.ItemIndex);
  FLegend.Colors := FView.Colors;
  ArrangeFields;
  cbTypeChange(nil);
end;

function TfmFileMap.SelectedType: TDataType;
begin
  Result := cbType.Items.Objects[cbType.ItemIndex] as TDataType;
end;

procedure TfmFileMap.cbTypeChange(Sender: TObject);
begin
  if FLoading then
    Exit;
  ckBigEndian.Enabled := SelectedType.Size > 1;
  if FView.Calc = nil then
    Exit;
  if (FView.Colors = mcValue) and ((FView.Calc.DataType <> SelectedType) or
    (FView.Calc.BigEndian <> ckBigEndian.Checked)) or
    (FView.Calc.Layout.PerRow > 0) and (FView.Calc.Layout.UnitSize <> UnitSize) then
    Start;
end;

procedure TfmFileMap.ViewRange(Sender: TObject);
begin
  if FView.HasRange then
    FLegend.SetEnds(MapNumberText(FView.Lo), MapNumberText(FView.Hi))
  else
    FLegend.SetEnds('', '');
end;

procedure TfmFileMap.acRecalcUpdate(Sender: TObject);
begin
  acRecalc.Enabled := (Host <> nil) and (Host.CurrentEditor <> nil);
end;

procedure TfmFileMap.acRecalcExecute(Sender: TObject);
begin
  Start;
end;

procedure TfmFileMap.acShowAllUpdate(Sender: TObject);
begin
  acShowAll.Enabled := (FEditor <> nil) and ((FLength >= 0) or (FZoom > 0) and (PerRow > 0) or
    (RowsStart > 0));
end;

procedure TfmFileMap.acShowAllExecute(Sender: TObject);
begin
  FLength := -1;
  FZoom := 0;
  if RowsStart > 0 then
  begin
    RowsOf(FEditor)^.Start := 0;
    ShowRows;
  end;
  Start;
end;

procedure TfmFileMap.PictureUpdate(Sender: TObject);
begin
  (Sender as TAction).Enabled := FView.Calc <> nil;
end;

procedure TfmFileMap.acSavePngExecute(Sender: TObject);
var
  FileName: string;
  Save: TGateSave;
begin
  if not Host.AskSaveName(STR_MAP_SAVE, STR_MAP_SAVE_FILTER, 'png', FileName) then
    Exit;
  Finish;
  Save := TGateSave.Create(FileName);
  try
    FView.SavePng(Save.Stream);
    Save.Commit('');
  finally
    Save.Free;
  end;
end;

procedure TfmFileMap.acCopyExecute(Sender: TObject);
var
  Writer: TClipWriter;
begin
  Writer := TClipWriter.Create;
  try
    Finish;
    Writer.Put(CF_DIB, FView.AsDib);
  finally
    Writer.Free;
  end;
end;

initialization
  CmdAddMenu(CMD_FILEMAP, 'tools', 'Shows or hides the window that shows the data as a picture.', 'ui');
  CmdAddWindow('FileMap', 'Recalc', 'view',
    'Draws the picture of the file map again from the current data.', 'ui,read-editor');
  CmdAddWindow('FileMap', 'ShowAll', 'view', 'Shows the whole file in the file map again.', 'ui');
  CmdAddWindow('FileMap', 'StartAtCursor', 'view',
    'Begins the picture of the file map at the cursor or the selection (in rows only).', 'ui,read-editor');
  CmdAddWindow('FileMap', 'SavePng', 'file',
    'Saves the picture of the file map as a PNG file (parameter 1: its name).', 'write-file');
  CmdAddWindow('FileMap', 'Copy', 'edit',
    'Copies the picture of the file map to the clipboard.', 'write-clipboard');
  RegisterModule(TFileMapWindow);

end.
