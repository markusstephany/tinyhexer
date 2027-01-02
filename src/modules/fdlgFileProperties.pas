(*
  Tiny Hexer - dialog: file properties
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgFileProperties;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, Windows, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, Buttons, ExtCtrls, uModules;

const
  FILE_ATTRIBUTE_NOT_CONTENT_INDEXED  = $00002000;
  FILE_ATTRIBUTE_SPARSE_FILE          = $00000200;
  FILE_ATTRIBUTE_REPARSE_POINT        = $00000400;
  FILE_ATTRIBUTE_ENCRYPTED            = $00004000;


type
  TdlgFileProperties = class(TMTHForm)
    btnHelp: TTHButton;
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    btnApply: TTHButton;
    Image1: TImage;
    edFileName: TTHEdit;
    Label1: TLabel;
    edFileType: TEdit;
    Label2: TLabel;
    edLocation: TEdit;
    Label3: TLabel;
    edShortName: TEdit;
    Label4: TLabel;
    Label5: TLabel;
    edFileSize: TTHEdit;
    edEditorSize: TTHEdit;
    Label6: TLabel;
    Label7: TLabel;
    Label8: TLabel;
    Label9: TLabel;
    cbHidden: TCheckBox;
    cbReadOnly: TCheckBox;
    cbArchive: TCheckBox;
    cbSystem: TCheckBox;
    cbCompressed: TCheckBox;
    cbDirectory: TCheckBox;
    cbEncrypted: TCheckBox;
    cbOffline: TCheckBox;
    cbSparse: TCheckBox;
    cbNotIndexed: TCheckBox;
    cbReparsePoint: TCheckBox;
    cbTemporary: TCheckBox;
    dtCreated: TTHEdit;
    dtModified: TTHEdit;
    dtLastAccess: TTHEdit;
    procedure FormCreate(Sender: TObject);
    procedure ChangesMade(Sender: TObject);
    procedure btnApplyClick(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
  private
    FDirectory: string;
    FFileInfo: TByHandleFileInformation;
    FDateModified: Boolean;
    FDatesModified: array[0..2] of Boolean; // created, modified, last access
    FAttrModified: boolean;
    FFormat: string;
    FHost: IModuleHost;
    procedure GetProperties;
    function GetSizeValue(ed: TEdit): int64;
    function DatesValid: Boolean;
  public
  end;

// of the current editor, which has a file
function EditFileProperties(const Host: IModuleHost): boolean;

implementation

uses
  THHexEditor, THWinApi, THFileGate, uUtils,
  uVclDialogs; // MessageDlg in the design, after Dialogs

{$R *.lfm}

function EditFileProperties(const Host: IModuleHost): boolean;
var
  s: string;
begin
  with TdlgFileProperties.Create(Application) do
  try
    FHost := Host;
    s := Host.CurrentEditor.FileName;
    FDirectory := Copy(s, 1, GetFileNameIndex(s) - 1);
    GetProperties;
    Result := ShowModal = mrOK;
  finally
    Free;
  end;
end;

resourcestring
  STR_ODI_BYTE = '%s byte';
  STR_ODI_BYTES = '%s bytes';
  STR_ALTERNATE_STREAM_TYPE = 'Alternate file data stream';
  STR_INVALID_DATE = '"%s" is not a valid date and time.';

// 64 bit, for files of 2 GiB and more
function MakeNiceNumber(i: int64): string;
begin
  if i = 1 then
    Result :=  Format(STR_ODI_BYTE, ['1'])
  else
    Result := Format(STR_ODI_BYTES, [Format('%.0n', [i+0.0])]);
end;

// without the dos time, which rounds to even seconds and knows no time
// before 1980
function FileTimeToDateTime( file_time : _FILETIME ) : TDateTime;
var
  LocalFileTime : TFileTime;
  st: TSystemTime;
begin
  Result := now;
  if FileTimeToLocalFileTime( file_time, LocalFileTime ) and
    FileTimeToSystemTime(LocalFileTime, st) then
    Result := SystemTimeToDateTime(st);
end;

function DateTimeToFileTime( date_time : TDateTime ) : _FILETIME;
var
  LocalFileTime : TFileTime;
  st: TSystemTime;
begin
  FillChar(Result, sizeof(Result), 0);
  DateTimeToSystemTime(date_time, st);
  if not (SystemTimeToFileTime(st, LocalFileTime) and
    LocalFileTimeToFileTime(LocalFileTime, Result)) then
    RaiseLastOSError;
end;

procedure TdlgFileProperties.GetProperties;
var
  s: string;
  s1: string;
begin
  s := FHost.CurrentEditor.FileName;
  edFileName.Text := Copy(s, Length(FDirectory)+1, MaxInt);
  s1 := '';
  Image1.Picture.Icon.Handle := GetFileIconHandle(s, True, @s1);
  if Pos(':', edFileName.Text) > 0 then
  begin
    edFileType.Text := '('+STR_ALTERNATE_STREAM_TYPE+')';
    edFileName.ReadOnly := True;
    edFileName.ParentColor := True;
  end
  else
  begin
    edFileType.Text := s1;
    edFileName.ReadOnly := False;
    edFileName.Color := clWindow;
  end;
  edLocation.Text := FDirectory;
  edShortName.Text := ExtractShortPathName(s);
  edEditorSize.Text := MakeNiceNumber(FHost.CurrentEditor.DataSize);
  if GateInfo(s, FFileInfo) then
    with FFileInfo do
    begin
      edFileSize.Text := MakeNiceNumber(LowHigh64(nFileSizeHigh, nFileSizeLow));
      dtCreated.Text := FormatDateTime(FFormat,FileTimeToDateTime(ftCreationTime));
      dtModified.Text := FormatDateTime(FFormat,FileTimeToDateTime(ftLastWriteTime));
      dtLastAccess.Text := FormatDateTime(FFormat,FileTimeToDateTime(ftLastAccessTime));

      cbArchive.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_ARCHIVE);
      cbCompressed.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_COMPRESSED);
      cbDirectory.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY);
      cbEncrypted.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_ENCRYPTED);
      cbHidden.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_HIDDEN);
      cbNotIndexed.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_NOT_CONTENT_INDEXED);
      cbOffline.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_OFFLINE);
      cbReadOnly.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_READONLY);
      cbReparsePoint.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT);
      cbSparse.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_SPARSE_FILE);
      cbSystem.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_SYSTEM);
      cbTemporary.Checked := Bool(dwFileAttributes and FILE_ATTRIBUTE_TEMPORARY);
    end
  else
  begin
    edFileSize.Text := '';

    dtCreated.Text := '';
    dtModified.Text := '';
    dtLastAccess.Text := '';

    cbArchive.Checked := False;
    cbCompressed.Checked := False;
    cbDirectory.Checked := False;
    cbEncrypted.Checked := False;
    cbHidden.Checked := False;
    cbNotIndexed.Checked := False;
    cbOffline.Checked := False;
    cbReadOnly.Checked := False;
    cbReparsePoint.Checked := False;
    cbSparse.Checked := False;
    cbSystem.Checked := False;
    cbTemporary.Checked := False;
  end;
  btnApply.Enabled := False;
  FDateModified := False;
  FillChar(FDatesModified, SizeOf(FDatesModified), 0);
  FAttrModified := False;
end;


// the number is the text before the first space, the word after it may
// be in any language
function TdlgFileProperties.GetSizeValue(ed: TEdit): int64;
var
  s: string;
  i: integer;
begin
  s := Trim(ed.Text);
  i := Pos(' ', s);
  if i > 0 then
    s := Copy(s, 1, i - 1);
  s := StringReplace(s,FormatSettings.ThousandSeparator,'',[rfReplaceAll]);
  Result := CheckRadixToInt64(s);
end;


// an invalid date is reported
function GetDateTime(ed:Tedit): TDateTime;
begin
  if not TryStrToDateTime(ed.Text, Result) then
    raise Exception.CreateFmt(STR_INVALID_DATE, [ed.Text]);
end;


// a changed time that is no date is an input error: a message, the field
// gets the focus, nothing is written and the dialog stays open
function TdlgFileProperties.DatesValid: Boolean;
const
  Count = 3;
var
  Fields: array[0..Count - 1] of TTHEdit;
  i: Integer;
  dt: TDateTime;
begin
  Result := True;
  if not FDateModified then
    Exit;
  Fields[0] := dtCreated;
  Fields[1] := dtModified;
  Fields[2] := dtLastAccess;
  for i := 0 to Count - 1 do
    if FDatesModified[i] and not TryStrToDateTime(Fields[i].Text, dt) then
    begin
      MessageDlg(Format(STR_INVALID_DATE, [Fields[i].Text]), mtError, [mbOK], 0);
      if Fields[i].CanFocus then
        Fields[i].SetFocus;
      Fields[i].SelectAll;
      Result := False;
      Exit;
    end;
end;

procedure TdlgFileProperties.FormCreate(Sender: TObject);
begin
  // the settings TryStrToDateTime reads the text back with (GetDateTime)
  FFormat := FormatSettings.ShortDateFormat + ' ' + FormatSettings.LongTimeFormat;
end;

procedure TdlgFileProperties.ChangesMade(Sender: TObject);
begin
  btnApply.Enabled := True;
  if (Sender = dtCreated) or (Sender = dtModified) or (Sender = dtLastAccess)
  then
    FDateModified := True;
  // only the changed times are written
  if Sender = dtCreated then
    FDatesModified[0] := True;
  if Sender = dtModified then
    FDatesModified[1] := True;
  if Sender = dtLastAccess then
    FDatesModified[2] := True;
  if Sender is TCheckBox then
    FAttrModified := True;
end;


procedure TdlgFileProperties.btnApplyClick(Sender: TObject);
var
  attr: DWORD;
  fn: string;
  pc, pa, pw: PFileTime;
begin
  if not DatesValid then
    Exit;
  try
    fn := FHost.CurrentEditor.FileName;
    // a new name in other case only is a new name, too
    if Copy(fn, Length(FDirectory)+1, MaxInt) <> edFileName.Text then
    begin
      if not GateRename(fn, FDirectory+edFileName.Text) then
        RaiseLastOSError;
      fn := FDirectory+edFileName.Text;
      FHost.RenameCurrent(fn);
      btnCancel.Caption := '&Close';
    end;
    if GetSizeValue(edEditorSize) <> FHost.CurrentEditor.DataSize then
    begin
      FHost.CurrentEditor.DataSize := GetSizeValue(edEditorSize);
      FHost.CurrentEditor.Changed;
      btnCancel.Caption := '&Close';
    end;
    if LowHigh64(FFileInfo.nFileSizeHigh, FFileInfo.nFileSizeLow) <> GetSizeValue(edFileSize) then
    begin
      if not GateResize(fn, GetSizeValue(edFileSize)) then
        RaiseLastOSError;
      btnCancel.Caption := '&Close';
    end;
    if FDateModified then
    begin
      // the dates are read before the file is opened, an invalid one stops here
      if FDatesModified[0] then
        FFileInfo.ftCreationTime := DateTimeToFileTime(GetDateTime(dtCreated));
      if FDatesModified[2] then
        FFileInfo.ftLastAccessTime := DateTimeToFileTime(GetDateTime(dtLastAccess));
      if FDatesModified[1] then
        FFileInfo.ftLastWriteTime := DateTimeToFileTime(GetDateTime(dtModified));
      pc := nil; pa := nil; pw := nil;
      if FDatesModified[0] then pc := @FFileInfo.ftCreationTime;
      if FDatesModified[2] then pa := @FFileInfo.ftLastAccessTime;
      if FDatesModified[1] then pw := @FFileInfo.ftLastWriteTime;
      if not GateSetTimes(fn, pc, pa, pw) then
        RaiseLastOSError;
      btnCancel.Caption := '&Close';
    end;
    if FAttrModified then
    begin
      attr := FFileInfo.dwFileAttributes and not (FILE_ATTRIBUTE_ARCHIVE or
        FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_NOT_CONTENT_INDEXED or
        FILE_ATTRIBUTE_OFFLINE or FILE_ATTRIBUTE_SYSTEM or
        FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_TEMPORARY);

      if cbArchive.Checked then attr := attr or FILE_ATTRIBUTE_ARCHIVE;
      if cbHidden.Checked then attr := attr or FILE_ATTRIBUTE_HIDDEN;
      if cbNotIndexed.Checked then attr := attr or FILE_ATTRIBUTE_NOT_CONTENT_INDEXED;
      if cbOffline.Checked then attr := attr or FILE_ATTRIBUTE_OFFLINE;
      if cbReadOnly.Checked then attr := attr or FILE_ATTRIBUTE_READONLY;
      if cbSystem.Checked then attr := attr or FILE_ATTRIBUTE_SYSTEM;
      if cbTemporary.Checked then attr := attr or FILE_ATTRIBUTE_TEMPORARY;
      if not GateSetAttributes(fn, attr) then
        RaiseLastOSError;
      btnCancel.Caption := '&Close';
    end;
  finally
    GetProperties;
  end;
end;

procedure TdlgFileProperties.btnOKClick(Sender: TObject);
begin
  // the button has set ModalResult already: an input error or a failed
  // change keeps the dialog open
  if btnApply.Enabled then
  begin
    if not DatesValid then
    begin
      ModalResult := mrNone;
      Exit;
    end;
    try
      btnApply.Click;
    except
      ModalResult := mrNone;
      raise;
    end;
  end;
  ModalResult := mrOK;
end;


end.
