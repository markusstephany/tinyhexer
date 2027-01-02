(*
  Tiny Hexer - module: status window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a tool window that displays the currently selected data
  in various formats
*)

unit fdlgStatusWindow;

{$mode delphi}

interface

uses
  Classes, Controls, Forms, Menus, ComCtrls, ImgList, THLists, THHexEditor,
  uInfoKinds, uModules, uMTHForm;

type
  TInfoRecords = array of TInfoRecord;

  TdlgStatusWindow = class(TMTHForm)
    PopupMenu1: TPopupMenu;
    BigEndian1: TMenuItem;
    CopyAll1: TMenuItem;
    lvData: TTHListView;
    N1: TMenuItem;
    Numberformat1: TMenuItem;
    Hexadecimal1: TMenuItem;
    Decimal1: TMenuItem;
    Octal1: TMenuItem;
    N2: TMenuItem;
    Auto1: TMenuItem;
    Copycurrentvalue1: TMenuItem;
    ImageList1: TImageList;
    N3: TMenuItem;
    Manageinfos1: TMenuItem;
    procedure FormShow(Sender: TObject);
    procedure FormHide(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure BigEndian1Click(Sender: TObject);
    procedure CopyAll1Click(Sender: TObject);
    procedure Hexadecimal1Click(Sender: TObject);
    procedure PopupMenu1Popup(Sender: TObject);
    procedure Copycurrentvalue1Click(Sender: TObject);
    procedure Manageinfos1Click(Sender: TObject);
  private
    // of the editor, FSelStart -1: there is none
    FData: string;
    FFileName: string;
    FHasFile: Boolean;
    FDataSize, FSelStart, FSelCount: Int64;
    FInfoRecords: TInfoRecords;
    procedure ShowData(const Value: string; Force: Boolean);
    procedure UpdateData(Editor: TCustomTHHexEditor; Force: Boolean = False);
    // of the current editor
    procedure UpdateAll;
    procedure AddInfoRecord(const Info: TInfoRecord);
    function InfoText(const Info: TInfoRecord): string;
    procedure UseInfoRecords;
    procedure LoadInfos;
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
  end;

  TStatusWindow = class(TModule)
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
  Windows, Types, SysUtils, Graphics, Math, THDataTypes, THWideTypes, THBytes, THGdi, THThemeCore,
  THClipGate, THFileGate, uCmdSpec, uPersistence, fdlgManageInfos;

{$R *.lfm}

const
  CMD_STATUSWINDOW = 'ToolsStatusWindow';
  SECTION = 'Status window';
  // so many bytes from the cursor on
  MAX_DATA = 16;

resourcestring
  STR_STATUSWINDOW = 'Status window';
  STR_STATUSWINDOW_HINT = 'Show/hide the status window';

var
  Host: IModuleHost = nil;
  dlgStatusWindow: TdlgStatusWindow = nil;

class function TdlgStatusWindow.IsMade: Boolean;
begin
  Result := Assigned(dlgStatusWindow);
end;

class procedure TdlgStatusWindow.GetWindow(var F: TForm);
begin
  if dlgStatusWindow = nil then
    dlgStatusWindow := TdlgStatusWindow.Create(Application);
  F := dlgStatusWindow;
end;

{ TStatusWindow }

class function TStatusWindow.Name: string;
begin
  Result := 'statuswindow';
end;

procedure TStatusWindow.Stop;
begin
  Host := nil;
end;

procedure TStatusWindow.LoadSettings;
begin
  if TdlgStatusWindow.IsMade then
    dlgStatusWindow.LoadValues;
end;

procedure TStatusWindow.SaveSettings;
begin
  if TdlgStatusWindow.IsMade then
    dlgStatusWindow.SaveValues;
end;

procedure TStatusWindow.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  if not TdlgStatusWindow.IsMade or not dlgStatusWindow.Visible then
    Exit;
  case AEvent of
    meSelectionChanged, meEditorActivated, meEditorChanged, meEditorClose,
    meRestored, meActivated:
      dlgStatusWindow.UpdateData(Host.CurrentEditor);
    meNumberFormat: dlgStatusWindow.UpdateAll;
  end;
end;

procedure TStatusWindow.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
  Win: TToolWindow;
begin
  fdlgStatusWindow.Host := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_STATUSWINDOW;
  Cmd.Caption := STR_STATUSWINDOW;
  Cmd.Hint := STR_STATUSWINDOW_HINT;
  Cmd.Beside := 'ToolsValueEditor';
  Cmd.Place := mpBelow;
  Win := Default(TToolWindow);
  Win.Key := TdlgStatusWindow.ClassName;
  Win.Section := SECTION;
  Win.Shown := 'ToolVisible';
  Win.ValueSection := SECTION;
  Win.Values := 'items\';
  Win.IsForm := TdlgStatusWindow.IsMade;
  Win.GetForm := TdlgStatusWindow.GetWindow;
  Host.AddWindow(Cmd, Win);
end;

resourcestring
  STR_NOTAVAILABLE = 'n/a';
  STR_INVALID = 'invalid';

{ the three list images as small badges in the design: little endian, big
  endian, file information; single bytes have no byte order and no badge }
procedure BuildBadges(IL: TImageList);
const
  MASK_COLOR = $FF00FF;
var
  i: Integer;
  B: TBitmap;
  R: TRect;
  DC: HDC;
  Fnt, Old: HFONT;
  W: WideString;
begin
  IL.Clear;
  IL.Width := 16;
  IL.Height := 16;
  for i := 0 to 2 do
  begin
    B := TBitmap.Create;
    try
      B.SetSize(16, 16);
      B.Canvas.Brush.Color := MASK_COLOR;
      B.Canvas.FillRect(Rect(0, 0, 16, 16));
      B.Canvas.Brush.Color := THTheme.SubFill;
      B.Canvas.Pen.Color := THTheme.SubFill;
      B.Canvas.RoundRect(0, 1, 16, 15, 5, 5);
      case i of
        0: W := 'LE';
        1: W := 'BE';
      else
        W := GLYPH_INFO;
      end;
      DC := B.Canvas.Handle;
      if i < 2 then
        Fnt := CreateUiFont(-9, FW_SEMIBOLD)
      else
        Fnt := CreateSymbolFont(-10, False);
      Old := SelectObject(DC, Fnt);
      try
        SetBkMode(DC, TRANSPARENT);
        SetTextColor(DC, ColorToRGB(THTheme.Text));
        R := Rect(0, 1, 16, 15);
        DrawTextW(DC, PWideChar(W), Length(W), R, DT_CENTER or DT_VCENTER or
          DT_SINGLELINE or DT_NOPREFIX);
      finally
        SelectObject(DC, Old);
        DeleteObject(Fnt);
      end;
      IL.AddMasked(B, MASK_COLOR);
    finally
      B.Free;
    end;
  end;
end;

{ TdlgStatusWindow }

destructor TdlgStatusWindow.Destroy;
begin
  inherited;
  if dlgStatusWindow = Self then
    dlgStatusWindow := nil;
end;

function TdlgStatusWindow.StateName: string;
begin
  Result := ClassName;
end;

// the badges are bitmaps in the colours of the design
procedure TdlgStatusWindow.ThemeChanged;
begin
  BuildBadges(ImageList1);
  lvData.Invalidate;
end;

procedure TdlgStatusWindow.FormCreate(Sender: TObject);
begin
  BuildBadges(ImageList1);
  Auto1.Tag := Ord(ifAuto);
  Hexadecimal1.Tag := Ord(ifHex);
  Decimal1.Tag := Ord(ifDec);
  Octal1.Tag := Ord(ifOct);
  LoadInfos;
end;

procedure TdlgStatusWindow.FormShow(Sender: TObject);
begin
  UseInfoRecords;
  UpdateAll;
end;

procedure TdlgStatusWindow.FormHide(Sender: TObject);
begin
  SaveValues;
end;

// first - last (count)
function RangeText(First, Last, Count: Int64; NumberFormat: TInfoFormat): string;
begin
  if Count > 0 then
    Result := InfoNumber(First, NumberFormat) + ' - ' + InfoNumber(Last, NumberFormat) + ' (' +
      InfoNumber(Count, NumberFormat) + ')'
  else
    Result := STR_NOTAVAILABLE;
end;

function DataText(const Data: string; T: TDataType; BigEndian: Boolean;
  NumberFormat: TInfoFormat): string;
var
  B: TDataBytes;
begin
  if Length(Data) < T.Size then
    Exit(STR_NOTAVAILABLE);
  Move(Data[1], B, T.Size);
  if BigEndian then
    T.ChangeOrder(B);
  if not T.Valid(B) then
    Exit(STR_INVALID);
  if T is TIntegerType then
    Result := InfoNumber(TIntegerType(T).AsInt(B), NumberFormat, T.Size,
      TIntegerType(T).Signed)
  else if T is TWideIntType then
    Result := InfoWideNumber(B, TWideIntType(T), NumberFormat)
  else
    Result := T.ToText(B, dbDec);
end;

function BinaryText(const Data: string; BigEndian: Boolean): string;
var
  i, n: Integer;
begin
  Result := '';
  n := Length(Data);
  for i := 1 to n do
    if BigEndian then
      Result := Result + IntToRadixLen(Ord(Data[n + 1 - i]), 2, 8) + ' '
    else
      Result := Result + IntToRadixLen(Ord(Data[i]), 2, 8) + ' ';
end;

function FileSizeText(const FileName: string; NumberFormat: TInfoFormat): string;
var
  Size: Int64;
begin
  // the file of the editor, and nobody but the user sees it
  Size := OwnSize(FileName);
  if Size >= 0 then
    Result := InfoNumber(Size, NumberFormat)
  else
    Result := STR_NOTAVAILABLE;
end;

function TdlgStatusWindow.InfoText(const Info: TInfoRecord): string;
begin
  Result := STR_NOTAVAILABLE;
  if FSelStart < 0 then
    Exit;
  with Info do
    case Kind.Item of
      iiType: Result := DataText(FData, Kind.DataType, BigEndian, NumberFormat);
      iiBinary: Result := BinaryText(FData, BigEndian);
      iiFileName: Result := FFileName;
      iiCurPos: Result := InfoNumber(FSelStart, NumberFormat);
      iiCurSel:
        Result := RangeText(FSelStart, FSelStart + FSelCount - 1, FSelCount, NumberFormat);
      iiEOFCurPos: Result := InfoNumber(FDataSize - FSelStart - 1, NumberFormat);
      iiEOFCurSel:
        Result := RangeText(FDataSize - FSelStart - 1, FDataSize - (FSelStart + FSelCount),
          FSelCount, NumberFormat);
      iiEditorSize:
          Result := InfoNumber(FDataSize, NumberFormat);
      iiFileSize:
        if FHasFile then
          Result := FileSizeText(FFileName, NumberFormat);
    end;
end;

procedure TdlgStatusWindow.ShowData(const Value: string; Force: Boolean);
var
  i: Integer;
  s: string;
begin
  if FData <> Value then
    Force := True;
  FData := Value;
  for i := 0 to High(FInfoRecords) do
    // what is about the file changes without the data
    if Force or (FInfoRecords[i].Kind.Item >= iiFileName) then
    begin
      // runs on every move of the cursor: a row is written (and painted)
      // only when its text changes
      s := InfoText(FInfoRecords[i]);
      if lvData.Items[i].SubItems[0] <> s then
        lvData.Items[i].SubItems[0] := s;
    end;
end;

procedure TdlgStatusWindow.BigEndian1Click(Sender: TObject);
begin
  if Assigned(lvData.Selected) then
    with lvData.Selected, FInfoRecords[lvData.Selected.Index] do
    begin
      BigEndian := not BigEndian;
      if BigEndian then
        ImageIndex := 1
      else
        ImageIndex := 0;
      UpdateAll;
    end;
end;

procedure TdlgStatusWindow.CopyAll1Click(Sender: TObject);
var
  s: string;
  i, j: integer;
begin
  s := '';
  with lvData.Items do
    for i := 0 to Pred(Count) do
    begin
      s := s+Item[i].Caption;
      if Item[i].ImageIndex = 1 then
        s := s+' (Big Endian)';
      for j := 0 to Pred(Item[i].SubItems.Count) do
        s := s+#9+ Item[i].SubItems[j];
      s := s+#13#10;
    end;
  SetClipText(s);
end;

procedure TdlgStatusWindow.Hexadecimal1Click(Sender: TObject);
begin
  if Assigned(lvData.Selected) then
    with lvData.Selected, FInfoRecords[lvData.Selected.Index] do
    begin
      NumberFormat := TInfoFormat(TMenuItem(Sender).Tag);
      UpdateAll;
    end;
end;

procedure TdlgStatusWindow.PopupMenu1Popup(Sender: TObject);
begin
  CopyCurrentValue1.Enabled := lvData.Selected <> nil;
  CopyAll1.Enabled := lvData.Items.Count > 0;
  BigEndian1.Enabled := CopyCurrentValue1.Enabled and (lvData.Selected.ImageIndex in [0..1]);
  NumberFormat1.Enabled := CopyCurrentValue1.Enabled and FInfoRecords[lvData.Selected.Index].Kind.IsNumber;
  if NumberFormat1.Enabled then
    case FInfoRecords[lvData.Selected.Index].NumberFormat of
      ifAuto: Auto1.Checked := True;
      ifHex: Hexadecimal1.Checked := True;
      ifDec: Decimal1.Checked := True;
      ifOct: Octal1.Checked := True;
    end;
  BigEndian1.Checked := BigEndian1.Enabled and FInfoRecords[lvData.Selected.Index].BigEndian;
end;

procedure TdlgStatusWindow.Copycurrentvalue1Click(Sender: TObject);
begin
  SetClipText(lvData.Selected.SubItems[0]);
end;

procedure TdlgStatusWindow.UpdateData(Editor: TCustomTHHexEditor; Force: Boolean);
var
  s: string;
  n: Int64;
begin
  // the first one after the last editor was closed, and back again
  if (Editor = nil) <> (FSelStart < 0) then
    Force := True;
  s := '';
  FSelStart := -1;
  FHasFile := False;
  FFileName := STR_NOTAVAILABLE;
  if Editor <> nil then
  begin
    FSelStart := Min(Editor.SelStart, Editor.SelEnd);
    FSelCount := Abs(Editor.SelCount);
    FDataSize := Editor.DataSize;
    FHasFile := Editor.HasFile;
    if FHasFile then
      FFileName := Editor.Filename;
    n := MAX_DATA;
    if FSelCount in [1..MAX_DATA - 1] then
      n := FSelCount;
    n := Min(n, FDataSize - FSelStart);
    if n > 0 then
    begin
      SetLength(s, n);
      Editor.ReadBuffer(s[1], FSelStart, n);
    end;
  end;
  ShowData(s, Force);
end;

procedure TdlgStatusWindow.UpdateAll;
begin
  if Host <> nil then
    UpdateData(Host.CurrentEditor, True);
end;

procedure TdlgStatusWindow.AddInfoRecord(const Info: TInfoRecord);
begin
  SetLength(FInfoRecords, Length(FInfoRecords) + 1);
  FInfoRecords[High(FInfoRecords)] := Info;
end;

procedure TdlgStatusWindow.UseInfoRecords;
var
  i: integer;
begin
  with lvData.Items do
  begin
    BeginUpdate;
    try
      Clear;
      if Bool(Length(FInfoRecords)) then
        for i := 0 to Pred(Length(FInfoRecords)) do
          with FInfoRecords[i] do
          begin
            with Add do
            begin
              SubItems.Add(STR_NOTAVAILABLE);
              Caption := Kind.Caption;
              if Kind.Item >= iiFileName then
                ImageIndex := 2
              else
              if not Kind.HasOrder then
                ImageIndex := -1
              else
              begin
                if BigEndian then
                  ImageIndex := 1
                else
                  ImageIndex := 0;
              end;
            end;
          end;
    finally
      EndUpdate;
    end;
  end;
end;

procedure TdlgStatusWindow.LoadInfos;
var
  i: Integer;
  Key, Id: string;
  Kind: TInfoKind;
  Format: Int64;
begin
  FInfoRecords := nil;
  for i := 0 to LoadOptionInt(SECTION + '\items', 'Count', 0) - 1 do
  begin
    Key := SECTION + '\items\' + IntToStr(i);
    Id := LoadConfigString(nil, 'Id', '', Key);
    // the number may be wrong in an edited file
    if Id = '' then
      Break;
    Kind := FindInfoKind(Id);
    Format := LoadOptionInt(Key, 'NumberFormat', Ord(ifAuto));
    if (Format < Ord(Low(TInfoFormat))) or (Format > Ord(High(TInfoFormat))) then
      Format := Ord(ifAuto);
    if Kind <> nil then
      AddInfoRecord(InfoRecord(Kind, LoadOptionInt(Key, 'BigEndian', 0) <> 0, TInfoFormat(Format)));
  end;
  if FInfoRecords = nil then
    for i := 0 to InfoKindCount - 1 do
      if InfoKinds(i).Common then
        AddInfoRecord(InfoRecord(InfoKinds(i), InfoKinds(i).UsuallyBigEndian, ifAuto));
end;

procedure TdlgStatusWindow.LoadValues;
begin
  LoadInfos;
  UseInfoRecords;
  UpdateAll;
end;

procedure TdlgStatusWindow.SaveValues;
var
  i: Integer;
  Key: string;
begin
  DeleteConfigSection(nil, SECTION + '\items');
  SaveOptionInt(SECTION + '\items', 'Count', Length(FInfoRecords));
  for i := 0 to High(FInfoRecords) do
    with FInfoRecords[i] do
    begin
      Key := SECTION + '\items\' + IntToStr(i);
      SaveConfigString(nil, 'Id', Kind.Id, Key);
      SaveOptionInt(Key, 'BigEndian', Ord(BigEndian));
      SaveOptionInt(Key, 'NumberFormat', Ord(NumberFormat));
    end;
end;

procedure TdlgStatusWindow.Manageinfos1Click(Sender: TObject);
var
  sAll,
  sCur,
  sDef: TStrings;
  i: Integer;
  j: integer;
begin
  sAll := TStringList.Create;
  try
    sCur := TStringList.Create;
    try
      sDef := TStringList.Create;
      try
        for i := 0 to InfoKindCount - 1 do
          with InfoKinds(i) do
          begin
            sAll.AddObject(Caption, TObject(PackInfo(InfoRecord(InfoKinds(i), UsuallyBigEndian, ifAuto))));
            if Common then
              sDef.AddObject(Caption, sAll.Objects[i]);
          end;
        for j := 0 to High(FInfoRecords) do
          sCur.AddObject(FInfoRecords[j].Kind.Caption, TObject(PackInfo(FInfoRecords[j])));
        if ManageInfos(Host, sAll, sCur, sDef) then
        begin
          SetLength(FInfoRecords, sCur.Count);
          for j := 0 to Pred(sCur.Count) do
            FInfoRecords[j] := UnpackInfo(PtrInt(sCur.Objects[j]));
          UseInfoRecords;
          UpdateAll;
        end;
      finally
        sDef.Free;
      end;
    finally
      sCur.Free;
    end;
  finally
    sAll.Free;
  end;
end;

initialization
  CmdAddMenu(CMD_STATUSWINDOW, 'tools', 'Shows or hides the status window.', 'ui');
  RegisterModule(TStatusWindow);

end.
