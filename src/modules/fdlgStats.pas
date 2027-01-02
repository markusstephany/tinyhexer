(*
  Tiny Hexer - dialog: file statistics
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgStats;

{$MODE DELPHI}

interface

uses
  THFloat80,
  THButtons, THFields, THLists, THPanels, THThemeCore, uMTHForm, Windows, Messages, Forms, SysUtils, StdCtrls, Buttons, ExtCtrls,
  Controls, ComCtrls, Classes, uStatChart, uStatValues, uStatFigures, uStatRun, uStatReport, THDataTypes, Graphics, Menus,
  uModules;

type
  TdlgStats = class(TMTHForm)
    MathImage1: TStatChart;
    pnTop: TPanel;
    pnButtons: TPanel;
    lbByteUsage: TLabel;
    btnClose: TTHButton;
    btnExport: TTHButton;
    btnHelp: TTHButton;
    lbFigures: TLabel;
    lvFigures: TTHListView;
    cbDataType: TTHComboBox;
    cbScaleUsedRange: TCheckBox;
    lvBytes: TTHListView;
    Label1: TLabel;
    cbBigEndian: TCheckBox;
    lbNote: TLabel;
    pnWork: TPanel;
    lbWork: TLabel;
    pbWork: TTHProgressBar;
    btnWork: TTHButton;
    tmRun: TTimer;
    pmFigures: TPopupMenu;
    miCopy: TMenuItem;
    miCopyAll: TMenuItem;
    procedure lvBytesColumnClick(Sender: TObject; AColumn: TListColumn);
    procedure FormCreate(Sender: TObject);
    procedure cbDataTypeClick(Sender: TObject);
    procedure MathImage1Resize(Sender: TObject);
    procedure cbScaleUsedRangeClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormShow(Sender: TObject);
    procedure lvFiguresItemChecked(Sender: TObject; Item: TListItem);
    procedure lvFiguresPaintItem(Sender: TObject; Index: Integer; const ARect: TRect);
    procedure lvFiguresCustomDrawItem(Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure lvFiguresMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure miCopyClick(Sender: TObject);
    procedure miCopyAllClick(Sender: TObject);
    procedure pmFiguresPopup(Sender: TObject);
    procedure tmRunTimer(Sender: TObject);
    procedure btnWorkClick(Sender: TObject);
    procedure pnWorkResize(Sender: TObject);
  private
    FArray: PByteArray;
    FReport: TStatReport;
    FCalc: TStatCalc;         // not to be read while FRun is there
    FRun: TStatRun;
    FRunStart: QWord;
    FScaleWhole: Boolean;     // the choice for whole numbers
    FFilling: Boolean;
    FLoading: boolean;
    FAutoFile: string;
    FAutoClose: boolean;
    FHost: IModuleHost;
    procedure ReadType;
    function SelectedType: TDataType;
    procedure CalcStats;
    procedure StartRun(ARun: TStatRun);
    procedure StopRun;
    procedure RunDone;
    // instead of the graph; '' shows the graph again
    procedure ShowWork(const Text: string; Running: Boolean);
    procedure ShowByteUsage;
    procedure ExportAndClose(DoExport: Boolean);
    function FullText(F: TStatFigure): string;
    procedure ShowFigures;
    procedure ShowScale;
    procedure ShowColors;
    procedure CreateImageData;
    procedure Export(FName: string);
    procedure SaveOptions;
    procedure LoadOptions;
  protected
    procedure ThemeChanged; override;
    function WaitsForUser: Boolean; override;
  public
    destructor Destroy; override;
    // the bytes of the current editor
    procedure Execute(const Host: IModuleHost; FileName: string; Partial: boolean;
      Offset, DataSize: Int64; AAutoFile: string; AAutoClose: boolean);
  end;

implementation

uses
  Math, THBytes, THGdiColors, THGdi, THClipGate, THHtml, THVersion, THFileGate,
  uPersistence, THScriptFiles;

const
  SECTION = 'Statistics';
  EXPORT_SCRIPT = 'ex-statistics.ths';

{$R *.lfm}

resourcestring
  STR_STAT_SEL = '%s (selection)';
  STR_STAT_SAVE_TITLE = 'Export statistics';
  STR_STAT_SAVE_FILTER =
    'HTML (*.html;*.htm)|*.html;*.htm';
  STR_STAT_CALCULATING = 'Calculating...';
  STR_STAT_PERCENT = 'Calculating... %d %%';
  STR_STAT_CANCEL = 'Cancel';
  STR_STAT_CANCELLED = 'The calculation was cancelled.';
  STR_STAT_AGAIN = 'Calculate';

const
  STR_HTML_EXT = 'html'; // html instead of rtf


procedure TdlgStats.ReadType;
begin
  FReport.Values.Init(PByte(FArray), FReport.ByteCount, SelectedType, cbBigEndian.Checked);
end;

function TdlgStats.SelectedType: TDataType;
begin
  Result := TDataType(cbDataType.Items.Objects[cbDataType.ItemIndex]);
end;

// starts it; tmRunTimer shows the result
procedure TdlgStats.CalcStats;
var
  F: TStatFigure;
begin
  StopRun;
  FReport.Valid := False;
  ReadType;
  ShowScale;
  lbNote.Caption := '';
  for F := Low(F) to High(F) do
    FReport.Results[F] := Default(TStatResult);
  StartRun(TStatRun.Create(FCalc, FReport.Values, FReport.Figures, PByte(FArray), FReport.ByteCount));
  ShowFigures;
end;

procedure TdlgStats.StartRun(ARun: TStatRun);
begin
  FRun := ARun;
  FRunStart := GetTickCount64;
  if FRun.Whole then
    ShowWork(' ', False);
  tmRun.Enabled := True;
end;

procedure TdlgStats.StopRun;
begin
  tmRun.Enabled := False;
  FreeAndNil(FRun);
end;

procedure TdlgStats.tmRunTimer(Sender: TObject);
const
  // a short calculation shows no progress
  SHOW_AFTER = 200;
begin
  if FRun = nil then
    tmRun.Enabled := False
  else if FRun.Finished then
    RunDone
  else if GetTickCount64 - FRunStart >= SHOW_AFTER then
  begin
    ShowWork(Format(STR_STAT_PERCENT, [FRun.Percent]), True);
    pbWork.Position := FRun.Percent;
  end;
end;

procedure TdlgStats.RunDone;
var
  Whole, Done: Boolean;
  Error: string;
begin
  Whole := FRun.Whole;
  Done := FRun.Done;
  Error := FRun.Error;
  if Whole and Done then
  begin
    FReport.TakeWhole(FRun);
    ShowByteUsage;
  end;
  StopRun;
  if Whole and not Done then
  begin
    ShowFigures;
    if Error = '' then
      Error := STR_STAT_CANCELLED;
    ShowWork(Error, False);
    btnWork.Caption := STR_STAT_AGAIN;
    btnWork.Show;
    ExportAndClose(False);
    Exit;
  end;
  FReport.TakeNumbers(FCalc);
  lbNote.Caption := FReport.Note;
  if not Done then
    // cancelled: these figures are not shown then
    FReport.Figures := FReport.Figures - ORDERED_FIGURES
  else if (FReport.Figures * ORDERED_FIGURES <> []) and not FCalc[sfMedian].Known then
    // ticked while it was calculated
    StartRun(TStatRun.CreateMore(FCalc, FReport.Figures));
  ShowFigures;
  ShowWork('', False);
  CreateImageData;
  if FRun = nil then
    ExportAndClose(True);
end;

procedure TdlgStats.ShowWork(const Text: string; Running: Boolean);
begin
  lbWork.Caption := Text;
  pbWork.Visible := Running;
  if Running then
    btnWork.Caption := STR_STAT_CANCEL;
  btnWork.Visible := Running;
  pnWork.Visible := Text <> '';
  if pnWork.Visible then
    pnWork.BringToFront;
end;

procedure TdlgStats.pnWorkResize(Sender: TObject);
var
  Y: Integer;
begin
  Y := (pnWork.ClientHeight - (btnWork.Top + btnWork.Height - lbWork.Top)) div 2 - lbWork.Top;
  lbWork.SetBounds(0, lbWork.Top + Y, pnWork.ClientWidth, lbWork.Height);
  pbWork.SetBounds((pnWork.ClientWidth - pbWork.Width) div 2, pbWork.Top + Y, pbWork.Width, pbWork.Height);
  btnWork.SetBounds((pnWork.ClientWidth - btnWork.Width) div 2, btnWork.Top + Y, btnWork.Width, btnWork.Height);
end;

procedure TdlgStats.btnWorkClick(Sender: TObject);
begin
  if FRun <> nil then
    FRun.Terminate
  else
    CalcStats;
end;

// started with a file; once
procedure TdlgStats.ExportAndClose(DoExport: Boolean);
var
  FName: string;
begin
  FName := FAutoFile;
  if FName = '' then
    Exit;
  FAutoFile := '';
  try
    if DoExport then
      Export(FName);
  finally
    // also when the file cannot be written: nobody else would close it
    if FAutoClose then
      PostMessage(Handle, WM_CLOSE, 0, 0);
  end;
end;

// a value only for the chosen figures, the reason also for the others
procedure TdlgStats.ShowFigures;
var
  F: TStatFigure;
  It: TListItem;
  S: string;
begin
  FFilling := True;
  lvFigures.BeginUpdate;
  try
    while lvFigures.Items.Count <= Ord(High(F)) do
    begin
      It := lvFigures.Items.Add;
      It.SubItems.Add('');
      It.SubItems.Add('');
    end;
    for F := Low(F) to High(F) do
    begin
      It := lvFigures.Items[Ord(F)];
      It.Caption := StatFigureName(F, SelectedType);
      It.Checked := F in FReport.Figures;
      S := FullText(F);
      if (FRun <> nil) and (F in FReport.Figures) and not FReport.Results[F].Known then
        S := STR_STAT_CALCULATING
      // a number of values, no value
      else if F <> sfDistinct then
        S := ShortNumbers(S, SelectedType.Kind <> nkWhole);
      It.SubItems[1] := S;
    end;
  finally
    lvFigures.EndUpdate;
    FFilling := False;
  end;
  lvFigures.Invalidate;
  btnExport.Enabled := FReport.Valid;
end;

function TdlgStats.FullText(F: TStatFigure): string;
begin
  Result := '';
  if (F in FReport.Figures) or not FReport.Results[F].Valid then
    Result := FReport.Results[F].Text;
end;

procedure TdlgStats.lvFiguresItemChecked(Sender: TObject; Item: TListItem);
var
  F: TStatFigure;
begin
  if FFilling or FLoading then
    Exit;
  F := TStatFigure(Item.Index);
  if Item.Checked = (F in FReport.Figures) then
    Exit;
  if Item.Checked then
    Include(FReport.Figures, F)
  else
    Exclude(FReport.Figures, F);
  if not FReport.Valid then
    Exit;
  if (F in FReport.Figures) and not FReport.Results[F].Known and (FRun = nil) then
    StartRun(TStatRun.CreateMore(FCalc, FReport.Figures));
  ShowFigures;
  CreateImageData;
end;

// the sample of the line in the chart, pale if it is not there
procedure TdlgStats.lvFiguresPaintItem(Sender: TObject; Index: Integer; const ARect: TRect);
var
  F: TStatFigure;
  R: TRect;
  X, Y, Len: Integer;
  C: TColor;
begin
  lvFigures.Canvas.Brush.Style := bsSolid;
  F := TStatFigure(Index);
  if (LINE_COLOR[F] < 0) or (FReport.Results[F].Known and (Length(FReport.Results[F].Levels) = 0)) then
    Exit;
  C := LineColor(F, False);
  if not (F in FReport.Figures) then
    C := TColor(BlendRgb(ListFrameInnerColor(lvFigures), ColorToRGB(C), 0.4));
  R := lvFigures.Items[Index].DisplayRectSubItem(1, drBounds);
  Y := (R.Top + R.Bottom) div 2;
  lvFigures.Canvas.Brush.Color := C;
  Len := LINE_DASH[F];
  if Len = 0 then
    Len := 28;
  X := R.Left + 4;
  while X < R.Left + 32 do
  begin
    lvFigures.Canvas.FillRect(X, Y - 1, Min(X + Len, R.Left + 32), Y + 1);
    Inc(X, Len + 4);
  end;
end;

procedure TdlgStats.lvFiguresCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  with FReport.Results[TStatFigure(Item.Index)] do
    if Known and not Valid then
      Sender.Canvas.Font.Color := THTheme.TextDisabled;
end;

// the full number if the list shows a shorter one
procedure TdlgStats.lvFiguresMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  It: TListItem;
  S: string;
begin
  S := '';
  It := lvFigures.GetItemAt(X, Y);
  if It <> nil then
    S := FullText(TStatFigure(It.Index));
  if (S <> '') and (S = It.SubItems[1]) then
    S := '';
  if S = lvFigures.Hint then
    Exit;
  Application.CancelHint;
  lvFigures.Hint := S;
end;

procedure TdlgStats.pmFiguresPopup(Sender: TObject);
begin
  miCopy.Enabled := (lvFigures.Selected <> nil) and (FullText(TStatFigure(lvFigures.Selected.Index)) <> '');
  miCopyAll.Enabled := FReport.Valid;
end;

procedure TdlgStats.miCopyClick(Sender: TObject);
begin
  if (lvFigures.Selected <> nil) and (FullText(TStatFigure(lvFigures.Selected.Index)) <> '') then
    SetClipText(FullText(TStatFigure(lvFigures.Selected.Index)));
end;

// with the names, what is shown
procedure TdlgStats.miCopyAllClick(Sender: TObject);
var
  F: TStatFigure;
  S: string;
begin
  S := '';
  for F := Low(F) to High(F) do
    if FullText(F) <> '' then
      S := S + StatFigureName(F, SelectedType) + #9 + FullText(F) + #13#10;
  SetClipText(S);
end;

// numbers with decimals: always the used range, the whole one shows nothing of the data
procedure TdlgStats.ShowScale;
var
  Old: Boolean;
begin
  Old := FLoading;
  FLoading := True;
  try
    cbScaleUsedRange.Enabled := SelectedType.Kind = nkWhole;
    cbScaleUsedRange.Checked := FScaleWhole or not cbScaleUsedRange.Enabled;
  finally
    FLoading := Old;
  end;
end;

// the lcl passes the list items typed
function SortList(I1, I2: ComCtrls.TListItem; lParamSort: PtrInt): Integer stdcall;
begin
  case ABS(lParamSort) of
    // 64 bit counts
    2, 3: Result := CompareValue(StrToInt64(I1.SubItems[0]), StrToInt64(I2.SubItems[0]));
  else
    Result := CompareValue(PtrUInt(I1.Data), PtrUInt(I2.Data));
  end;
  if lParamSort < 0 then
    Result := -Result;
end;

procedure TdlgStats.lvBytesColumnClick(Sender: TObject; AColumn: TListColumn);
begin
  with lvBytes do
  begin
    if (AColumn.Index + 1) = Abs(Tag) then
      Tag := -Tag
    else
      Tag := -(AColumn.Index + 1);
    CustomSort(SortList, Tag);
  end;
end;

procedure TdlgStats.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  FReport := TStatReport.Create;
  for i := 0 to DataTypeCount - 1 do
    if DataTypes(i).Kind <> nkNone then
      cbDataType.Items.AddObject(DataTypes(i).Name, DataTypes(i));
  cbDataType.ItemIndex := 0;
  FArray := nil;
  FCalc := TStatCalc.Create;
  FReport.Figures := DEFAULT_FIGURES;
  FLoading := True;
  CreateImageData;
end;

destructor TdlgStats.Destroy;
begin
  StopRun;
  inherited Destroy;
  FCalc.Free;
  FReport.Free;
end;

procedure TdlgStats.ShowByteUsage;
var
  i: Integer;
begin
  if lvBytes.Items.Count > 0 then
    Exit;
  with lvBytes.Items do
  begin
    BeginUpdate;
    try
      if FReport.ByteCount > 0 then
        for i := 0 to 255 do
          with Add do
          begin
            Caption := ByteName(i);
            Data := Pointer(i);
            SubItems.Add(IntToStr(FReport.Bytes[i]));
            SubItems.Add(BytePercent(FReport.Bytes[i], FReport.ByteCount));
          end;
    finally
      EndUpdate;
    end;
  end;
end;


procedure TdlgStats.cbDataTypeClick(Sender: TObject);
begin
  if not FLoading then
    CalcStats;
end;

procedure TdlgStats.CreateImageData;
begin
  ReadType;
  FReport.ScaleUsed := cbScaleUsedRange.Checked;
  FReport.Draw(MathImage1);
end;

procedure TdlgStats.MathImage1Resize(Sender: TObject);
begin
  if FLoading then
    Exit;
  CreateImageData;
end;

procedure TdlgStats.cbScaleUsedRangeClick(Sender: TObject);
begin
  if FLoading then
    Exit;
  FScaleWhole := cbScaleUsedRange.Checked;
  CreateImageData;
end;

procedure TdlgStats.Export(FName: string);
begin
  ShownReport := FReport;
  try
    FHost.RunScript(ScriptsSubFolder(SCRIPTS_EXPORT) + EXPORT_SCRIPT,
      Format('"%s",%d,%d,"%s","%s","%s","%s"', [FName, FReport.Offset, FReport.ByteCount, SelectedType.Id,
      BoolToStr(cbBigEndian.Checked, 'Big endian', 'Little endian'), StatFiguresToText(FReport.Figures),
      BoolToStr(FReport.ScaleUsed, '1', '0')]));
  finally
    ShownReport := nil;
  end;
end;

function TdlgStats.WaitsForUser: Boolean;
begin
  // with a file and close it exports and closes by itself (FormShow)
  Result := not ((FAutoFile <> '') and FAutoClose);
end;


procedure TdlgStats.Execute(const Host: IModuleHost; FileName: string;
  Partial: boolean; Offset, DataSize: Int64; AAutoFile: string;
  AAutoClose: boolean);
begin
  FHost := Host;
  FAutoFile := AAutoFile;
  FAutoClose := AAutoClose;
  FReport.Offset := Offset;
  FArray := PByteArray(Host.CurrentEditor.GetFastPointer(Offset, DataSize));
  FReport.ByteCount := DataSize;
  if Partial then
    Caption := Format(STR_STAT_SEL, [Format(Caption, [FileName])])
  else
    Caption := Format(Caption, [FileName]);
  ShowModal;
end;

procedure TdlgStats.btnExportClick(Sender: TObject);
var
  fn: string;
begin
  if FHost.AskSaveName(STR_STAT_SAVE_TITLE, STR_STAT_SAVE_FILTER, STR_HTML_EXT, fn) then
    Export(fn);
end;

procedure TdlgStats.LoadOptions;
var
  T: TDataType;
begin
  LoadWindowState(Handle, SECTION);
  FLoading := True;
  try
    FScaleWhole := LoadOptionInt(SECTION, 'Scale', 0) <> 0;
    FReport.Figures := TextToStatFigures(LoadConfigString(nil, 'Figures',
      StatFiguresToText(DEFAULT_FIGURES), SECTION));
    cbBigEndian.Checked := LoadOptionInt(SECTION, 'BE', Ord(cbBigEndian.Checked)) <> 0;
    // an unknown type leaves the first one
    T := FindDataType(LoadConfigString(nil, 'Type', '', SECTION));
    cbDataType.ItemIndex := Max(cbDataType.Items.IndexOfObject(T), 0);
  finally
    FLoading := False;
  end;
end;

procedure TdlgStats.SaveOptions;
begin
  SaveWindowState(Handle, SECTION, WindowState, Visible);
  SaveOptionInt(SECTION, 'Scale', Ord(FScaleWhole));
  SaveConfigString(nil, 'Figures', StatFiguresToText(FReport.Figures), SECTION);
  SaveOptionInt(SECTION, 'BE', Ord(cbBigEndian.Checked));
  SaveConfigString(nil, 'Type', SelectedType.Id, SECTION);
end;

procedure TdlgStats.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  StopRun;
  SaveOptions;
end;

// the chart keeps the colours it was drawn with
procedure TdlgStats.ThemeChanged;
begin
  inherited ThemeChanged;
  ShowColors;
  // the chart only once it shows data (FormShow)
  if Visible and not FLoading and (cbDataType.ItemIndex >= 0) then
  begin
    CreateImageData;
    MathImage1.Invalidate;
  end;
end;

procedure TdlgStats.ShowColors;
begin
  pnWork.Color := StatColor(scBack);
  lbWork.Font.Color := StatColor(scText);
  lbNote.Font.Color := THTheme.TextSecondary;
end;

procedure TdlgStats.FormShow(Sender: TObject);
begin
  ShowColors;
  LoadOptions;
  CalcStats;
end;

end.
