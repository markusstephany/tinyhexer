(*
  Tiny Hexer - dialog: open a disk image
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgOpenDiskImage;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, Windows, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, ImgList, StdCtrls, CalcEditWithButton, ComCtrls, Buttons,
  uUtils, uDataConv, fdlgOpenDisk;

type
  TdlgOpenDiskImage = class(TMTHForm)
    Label1: TLabel;
    Label3: TLabel;
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    edCSec: TCalcEditWithButton;
    edFSec: TCalcEditWithButton;
    Label4: TLabel;
    cbSectorSize: TTHComboBox;
    Label5: TLabel;
    edFileName: TTHEdit;
    btnChoose: TTHButton;
    Label6: TLabel;
    edFileSize: TTHEdit;
    cbReadOnly: TCheckBox;
    procedure FormCreate(Sender: TObject);
    procedure btnChooseClick(Sender: TObject);
    procedure edFileNameChange(Sender: TObject);
    procedure cbSectorSizeClick(Sender: TObject);
    procedure edCSecChange(Sender: TObject);
    procedure edFSecChange(Sender: TObject);
  private
    FFileSize: int64;
    FInfo: TOpenDiskInfo;
    procedure UpdateFile(sName: string);
    procedure ShowFileSize;
    function SectorSize: Cardinal;
  protected
    procedure LoadState; override;
    procedure SaveState; override;
  public
    function CalcDiskImage(const sFile: string; var Info: TOpenDiskInfo): boolean;
    function GetDiskImage(var FirstSector: int64): TOpenDiskInfo;
    procedure CalcLastSector(var Info: TOpenDiskInfo);
  end;

var
  dlgOpenDiskImage: TdlgOpenDiskImage;

implementation
uses
  uStrings, uPersistence,
  THFileGate;

{$R *.lfm}

procedure TdlgOpenDiskImage.FormCreate(Sender: TObject);
begin
  cbSectorSize.Items.Add(Format(STR_ODI_BYTE, [Number2String(1)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(256)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(512)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(1* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(2* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(4* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(8* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(16* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(32* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(64* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(1* 1024* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(2* 1024* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(4* 1024* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(8* 1024* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(16* 1024* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(32* 1024* 1024)]));
  cbSectorSize.Items.Add(Format(STR_ODI_BYTES, [Number2String(64* 1024* 1024)]));
  cbSectorSize.ItemIndex := 2;
end;

procedure TdlgOpenDiskImage.btnChooseClick(Sender: TObject);
var
  sFile: string;
begin
  if LOpen_Dialog(STR_OPEN_IMAGE_TITLE, STR_OPENSAVE_ANY_FILTER, sFile, False, edFileName.Text) then
    edFileName.Text := sFile;
  edFileName.SetFocus;
end;

procedure TdlgOpenDiskImage.edFileNameChange(Sender: TObject);
begin
  UpdateFile(edFileName.Text);
end;

procedure TdlgOpenDiskImage.UpdateFile(sName: string);
const
  ISO_SIG = 'CD001';
var
  s: string;
  E: Cardinal;
  bls: cardinal;
  fs: TFileStream;
  ss: string[5];
begin
  E := SetErrorMode(SEM_FAILCRITICALERRORS);
  try
    s := sName;
    if FileExists(s) then
    begin
      bls := 512;
      FFileSize := GetFileSize(s);
      if FFileSize > $9006 then
      begin
        // check whether it's an iso image
        fs := TGateFileStream.Create(s, fmOpenRead or fmShareDenyNone);
        try
          ss[0] := #5;
          fs.Position := $8001;
          fs.ReadBuffer(ss[1], 5);
          if ss = ISO_SIG then
            bls := 2048
          else
          begin
            fs.Position := $8801;
            fs.ReadBuffer(ss[1], 5);
            if ss = ISO_SIG then
              bls := 2048
            else
            begin
              fs.Position := $9001;
              fs.ReadBuffer(ss[1], 5);
              if ss = ISO_SIG then
                bls := 2048
              else
              begin
                fs.Position := $4001;
                fs.ReadBuffer(ss[1], 5);
                if ss = ISO_SIG then
                  bls := 2048
              end;
            end;
          end;
        finally
          fs.Free;
        end;
        if bls = 2048 then
          cbSectorSize.ItemIndex := 4
        else
          if bls = 512 then
            cbSectorSize.ItemIndex := 2
      end;
    end
    else
      FFileSize := -1;
    ShowFileSize;
    btnOK.Enabled := FFileSize > 0;
  finally
    SetErrorMode(E);
  end;
end;

procedure TdlgOpenDiskImage.cbSectorSizeClick(Sender: TObject);
begin
  ShowFileSize;
end;

procedure TdlgOpenDiskImage.ShowFileSize;
begin
  if FFileSize = -1 then
    edFileSize.Text := '-'
  else
  begin
    edFileSize.Text := Format(STR_ODI_SIZE, [Number2String(FFileSize),
      Number2String(FFileSize div SectorSize)]);
    FInfo.Caption := ExpandFileName(edFileName.Text);
    FInfo.Device := ExpandFileName(edFileName.Text);
    FInfo.MediumType := mmtImage;
    FInfo.BytesPerSector := SectorSize;
    FInfo.SectorsAtOnce := edCSec.Value;
    FInfo.FirstSector := 0;
    CalcLastSector(FInfo);
  end;
end;

function TdlgOpenDiskImage.SectorSize: Cardinal;
begin
  case cbSectorSize.ItemIndex of
    0: Result := 1;
    1: Result := 256;
    3: Result := 1* 1024;
    4: Result := 2* 1024;
    5: Result := 4* 1024;
    6: Result := 8* 1024;
    7: Result := 16*1024;
    8: Result := 32*1024;
    9: Result := 64*1024;
   10: Result := 1* 1024* 1024;
   11: Result := 2* 1024* 1024;
   12: Result := 4* 1024* 1024;
   13: Result := 8* 1024* 1024;
   14: Result := 16*1024* 1024;
   15: Result := 32*1024* 1024;
   16: Result := 64*1024* 1024;
  else
    Result := ParseByteString(cbSectorSize.Text);
    if Result = 0 then
    Result := 512;
  end;
end;

procedure TdlgOpenDiskImage.LoadState;
begin
  edFSec.Value := LoadConfigInt(self, 'FirstSector', edFSec.Value);
  edCSec.Value := LoadConfigInt(self, 'Sectors', edCSec.Value);
  edFileName.Text := LoadConfigString(self, 'FileName', '');
  UpdateFile(edFileName.Text);
  cbSectorSize.ItemIndex := LoadConfigInt(self, 'SectorSize', cbSectorSize.ItemIndex);
  if cbSectorSize.ItemIndex = -1 then
    cbSectorSize.Text := LoadConfigString(self, 'SectorSizeV', cbSectorSize.Text);
  ShowFileSize;
end;

procedure TdlgOpenDiskImage.SaveState;
var
  j: int64;
begin
  SaveConfigString(self, 'FileName', edFileName.Text);
  if cbSectorSize.ItemIndex = -1 then
  begin
    j := SectorSize;
    case j of
      1: cbSectorSize.ItemIndex := 0;
      256: cbSectorSize.ItemIndex := 1;
      512: cbSectorSize.ItemIndex := 2;
      1* 1024: cbSectorSize.ItemIndex := 3;
      2* 1024: cbSectorSize.ItemIndex := 4;
      4* 1024: cbSectorSize.ItemIndex := 5;
      8* 1024: cbSectorSize.ItemIndex := 6;
      16*1024: cbSectorSize.ItemIndex := 7;
      32*1024: cbSectorSize.ItemIndex := 8;
      64*1024: cbSectorSize.ItemIndex := 9;
      1* 1024* 1024: cbSectorSize.ItemIndex := 10;
      2* 1024* 1024: cbSectorSize.ItemIndex := 11;
      4* 1024* 1024: cbSectorSize.ItemIndex := 12;
      8* 1024* 1024: cbSectorSize.ItemIndex := 13;
      16*1024* 1024: cbSectorSize.ItemIndex := 14;
      32*1024* 1024: cbSectorSize.ItemIndex := 15;
      64*1024* 1024: cbSectorSize.ItemIndex := 16;
    end;
  end;
  SaveConfigInt(self, 'SectorSize', cbSectorSize.ItemIndex);
  SaveConfigString(self, 'SectorSizeV', cbSectorSize.Text);
  SaveConfigInt(self, 'FirstSector', edFSec.Value);
  SaveConfigInt(self, 'Sectors', edCSec.Value);
end;


function TdlgOpenDiskImage.CalcDiskImage(const sFile: string;
  var Info: TOpenDiskInfo): boolean;
begin
  Result := False;
  if FileExists(sFile) and (GetFileSize( sFile) > 0) then
  begin
    try
      edFileName.Text := sFile;
      UpdateFile(sFile);
      Result := FFileSize > 0;
      if Result then
      begin
        Info := FInfo;
        FInfo.ReadOnly := cbReadOnly.Checked;
      end;
    except
      Result := False;
    end;
  end;
end;

function TdlgOpenDiskImage.GetDiskImage(var FirstSector: int64): TOpenDiskInfo;
begin
  Result := FInfo;
  Result.ReadOnly := cbReadOnly.Checked;
  // the first sector is only the start position, not the offset of the image
  Result.FirstSector := 0;
  FirstSector := edFSec.Value;
end;

procedure TdlgOpenDiskImage.CalcLastSector(var Info: TOpenDiskInfo);
begin
  if Info.BytesPerSector < 1 then
    raise Exception.Create(STR_ERR_SECTOR_SIZE);
  if (FFileSize mod Info.BytesPerSector) = 0 then
    Info.LastSector := (FFileSize div Info.BytesPerSector)-1
  else
    Info.LastSector := (FFileSize div Info.BytesPerSector);
end;

procedure TdlgOpenDiskImage.edCSecChange(Sender: TObject);
begin
  FInfo.SectorsAtOnce := edCSec.Value;
end;

procedure TdlgOpenDiskImage.edFSecChange(Sender: TObject);
begin
  FInfo.FirstSector := edFSec.Value;
end;

end.
