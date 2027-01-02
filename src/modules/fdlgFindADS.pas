(*
  Tiny Hexer - dialog: find alternate data streams
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgFindADS;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, THLists, uMTHForm, Windows, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, Buttons, StdCtrls, ComCtrls, shellapi, uVclDialogs, uModules;

type
  TdlgFindADS = class(TMTHForm)
    Label1: TLabel;
    cbDir: TTHEdit;
    btnSelectDir: TTHButton;
    btnFind: TTHButton;
    pnFooter: TTHFooter;
    cbRecurse: TCheckBox;
    lvStreams: TTHListView;
    btnOpen: TTHButton;
    btnSave: TTHButton;
    btnDelete: TTHButton;
    btnClose: TTHButton;
    lbFiles: TLabel;
    btnHelp: TTHButton;
    procedure btnSelectDirClick(Sender: TObject);
    procedure cbDirChange(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure lvStreamsSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure btnFindClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure cbDirKeyPress(Sender: TObject; var Key: Char);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure btnOpenClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
  private
    FNumOfFiles: integer;
    FNumProcessed: integer;
    FStreamList: TStringList;
    FIcons: TImageList;
    FIconIndex: TStringList; // number of an icon in windows -> index in FIcons
    FOldPercent: integer;
    // False: cancelled
    function ShowProgress(Percent: Byte): Boolean;
    function DirPath: string;
    procedure ListAlternateDataStreams(path: string; recursive: boolean);
    procedure CheckADS(fname: string);
    function FileIcon(const AName: string): Integer;
    procedure SaveOptions;
    procedure LoadOptions;
  public
    Host: IModuleHost;
  end;

implementation

uses
  FileCtrl, uUtils, uPersistence, THFileGate;

const
  SECTION = 'Data streams';

{$R *.lfm}

function TdlgFindADS.DirPath: string;
begin
  Result := ExcludeTrailingPathDelimiter(Trim(cbDir.Text));
  if (Length(Result) = 2) and (Result[2] = ':') then
    Result := Result + '\';
end;

procedure TdlgFindADS.btnSelectDirClick(Sender: TObject);
var
  sDir: string;
begin
  sDir := DirPath;
  if LSelectDirectory('', sDir, sDir) then
  begin
    cbDir.Text := sDir;
    cbDirChange(cbDir);
  end;
end;

procedure TdlgFindADS.cbDirChange(Sender: TObject);
begin
  cbRecurse.Enabled := (DirPath <> '') and DirectoryExists(DirPath);
  btnFind.Enabled := cbRecurse.Enabled;
end;

procedure TdlgFindADS.btnCloseClick(Sender: TObject);
begin
  Close;
end;

// the index of the small icon of a file in the image list of the list
function TdlgFindADS.FileIcon(const AName: string): Integer;
var
  Info: TSHFileInfoW;
  Ico: TIcon;
  Key: string;
begin
  FillChar(Info, SizeOf(Info), 0);
  SHGetFileInfoW(PWideChar(UnicodeString(AName)), 0, Info, SizeOf(Info),
    SHGFI_ICON or SHGFI_SYSICONINDEX or SHGFI_SMALLICON);
  if Info.hIcon = 0 then
    Exit(-1);
  Ico := TIcon.Create;
  try
    Ico.Handle := Info.hIcon; // the icon frees the handle
    Key := IntToStr(Info.iIcon);
    Result := FIconIndex.IndexOf(Key);
    if Result < 0 then
    begin
      Result := FIcons.AddIcon(Ico);
      FIconIndex.Add(Key);
    end;
  finally
    Ico.Free;
  end;
end;

procedure TdlgFindADS.CheckADS(fname: string);
var
  Stream: TDataStream;
  s: string;
begin
  for Stream in GateStreams(fname) do
  begin
    s := fname + ':' + Stream.Name;
    if FStreamList.IndexOf(s) >= 0 then
      Continue;
    FStreamList.Add(s);
    with lvStreams.Items.Add do
    begin
      Caption := fname;
      SubItems.Add(Stream.Name);
      SubItems.Add(Format('%.0n', [Stream.Size + 0.0])); // with thousands separators
      ImageIndex := FileIcon(fname);
    end;
  end;
end;

function TdlgFindADS.ShowProgress(Percent: Byte): Boolean;
var
  Cancel: Boolean;
begin
  Cancel := False;
  Host.ShowProgress(Self, Percent, Cancel);
  Result := not Cancel;
end;

resourcestring
  STR_FILESTOSCAN = '%0.n files to scan';
  STR_WARNDELETE = 'Do you really want to delete the selected stream(s)?';

// a directory is scanned once: as entry of its parent, the start
// directory as '.'; junctions and symbolic links are not followed, they can
// lead into a loop
function IsSubDir(const sr: TSearchRec): boolean;
begin
  // the reparse point flag of windows: faSymLink is marked 'platform'
  Result := (sr.Attr and faDirectory <> 0) and
    (sr.Attr and FILE_ATTRIBUTE_REPARSE_POINT = 0);
end;

procedure TdlgFindADS.ListAlternateDataStreams(path: string; recursive: boolean);
var
  sr: TSearchRec;
  i:integer;
begin
    if FindFirst(path + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if sr.Name <> '..' then
        begin
          if sr.Name = '.' then
          begin
            if FNumProcessed = 0 then
            begin
              Inc(FNumProcessed);
              CheckADS(ExcludeTrailingBackSlash(path));
            end;
          end
          else
          begin
            Inc(FNumProcessed);
            CheckADS(path + sr.Name);
            if recursive and IsSubDir(sr) then
              ListAlternateDataStreams(path + sr.Name+'\', True);
          end;
        end;
        if FNumOfFiles > 0 then
        begin
          i := MulDiv(FNumProcessed, 100, FNumOfFiles);
          if i <> FOldPercent then
          begin
            FOldPercent := i;
            if (not ShowProgress(i)) or IsEscOrMenuPressed then
              Abort;
            lbFiles.Caption := Format(STR_FILESTOSCAN, [FNumOfFiles-FNumProcessed+0.0]);
            Update;
          end;
        end;
      until FindNext(sr) <> 0
    finally
      SysUtils.FindClose(sr);
    end;
end;


procedure TdlgFindADS.lvStreamsSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  btnOpen.Enabled := lvStreams.SelCount > 0;
  btnDelete.Enabled := btnOpen.Enabled;
  btnSave.Enabled := (lvStreams.SelCount = 1) and (Host.CurrentEditor <> nil) and
    (Host.CurrentEditor.DataSize > 0);
end;

procedure TdlgFindADS.btnFindClick(Sender: TObject);

  procedure ShowFolder(const path: string);
  begin
    lbFiles.Canvas.Font := lbFiles.Font;
    lbFiles.Caption := MinimizeName(path, lbFiles.Canvas, lbFiles.Width);
  end;

  procedure EnumFiles(path: string; var num: integer; Recurse: boolean);
  var
    sr: TSearchRec;
  begin
    ShowFolder(path);
    Update;
    if FindFirst(path + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if IsEscOrMenuPressed then
          Abort;
        if (sr.Name <> '..') and ((sr.Name <> '.') or (num = 0)) then
        begin
          inc (num);
          if sr.Name <> '.' then
            if Recurse and IsSubDir(sr) then
            begin
              EnumFiles(path + sr.Name+'\', num, True);
              ShowFolder(path);
            end;
        end;
      until FindNext(sr) <> 0
    finally
      SysUtils.FindClose(sr);
    end;
  end;

var
  cr: TCursor;
begin
  cr := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    with lvStreams, lvStreams.Items do
    begin
      try
        Clear;
        FNumOfFiles := 0;
        FNumProcessed := 0;
        FOldPercent := -1; // so that the first progress is shown
        lbFiles.Visible := True;
        EnumFiles(IncludeTrailingPathDelimiter(DirPath), FNumOfFiles, cbRecurse.Checked);
        lbFiles.Caption := Format(STR_FILESTOSCAN, [FNumOfFiles+0.0]);
        Update;
        ListAlternateDataStreams(IncludeTrailingPathDelimiter(DirPath), cbRecurse.Checked);
      finally
        lbFiles.Visible := False;
        FStreamList.Clear;
      end;
    end;
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TdlgFindADS.FormCreate(Sender: TObject);
begin
  FIconIndex := TStringList.Create;
  FIcons := TImageList.Create(Self);
  FIcons.Width := 16;
  FIcons.Height := 16;
  lvStreams.Icons := FIcons;
  FStreamList := TStringList.Create;
  FStreamList.Sorted := True;
  cbDirChange(cbDir);
end;

procedure TdlgFindADS.FormDestroy(Sender: TObject);
begin
  FStreamList.Free;
  FIconIndex.Free;
end;

// enter in the path field starts the search
procedure TdlgFindADS.cbDirKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    if btnFind.Enabled then
      btnFind.Click;
  end;
end;

procedure TdlgFindADS.FormShow(Sender: TObject);
begin
  LoadOptions;
end;

procedure TdlgFindADS.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  SaveOptions;
end;

procedure TdlgFindADS.LoadOptions;
var
  s: string;
begin
  s := LoadConfigString(nil, 'Path', '', SECTION);
  if DirectoryExists(s) then
    cbDir.Text := s;
  cbRecurse.Checked := LoadOptionInt(SECTION, 'Recurse', 0) <> 0;
  cbDirChange(cbDir);
end;

procedure TdlgFindADS.SaveOptions;
begin
  SaveConfigString(nil, 'Path', DirPath, SECTION);
  SaveOptionInt(SECTION, 'Recurse', Ord(cbRecurse.Checked));
end;

procedure TdlgFindADS.btnOpenClick(Sender: TObject);
var
  s: string;
  i: integer;
begin
  s := '';
  with lvStreams.Items do
    if Count > 0 then
      for i := 0 to Pred(Count) do
        if Item[i].Selected then
          s := s+Item[i].Caption+':'+Item[i].SubItems[0]+#13#10;
  s := Trim(s);
  if s <> '' then
    Host.OpenFile(s);
end;

procedure TdlgFindADS.btnSaveClick(Sender: TObject);
var
  s: string;
  i: integer;
begin
  s := '';
  with lvStreams.Items do
    if Count > 0 then
      for i := 0 to Pred(Count) do
        if Item[i].Selected then
        begin
          s := s+Item[i].Caption+':'+Item[i].SubItems[0]+#13#10;
          Item[i].SubItems[1] := '';
        end;
  s := Trim(s);
  if s <> '' then
    Host.SaveCurrentAs(s);
end;

procedure TdlgFindADS.btnDeleteClick(Sender: TObject);
var
  i: integer;
begin
  if MsgDlg(mdWarningYN, STR_WARNDELETE, 0, mbNo) = mrYes then
  begin
    with lvStreams.Items do
      if Count > 0 then
        for i := Pred(Count) downto 0 do
          if Item[i].Selected then
          begin
            if not GateDelete(Item[i].Caption+':'+Item[i].SubItems[0]) then
              RaiseLastOSError
            else
              Item[i].Free;
          end;
  end;
end;

end.
