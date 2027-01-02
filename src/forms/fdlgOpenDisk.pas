(*
  Tiny Hexer - dialog: open a drive
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgOpenDisk;

{$MODE DELPHI}

interface

uses
  uMTHForm, SysUtils, Windows, Classes, Graphics, Controls,
  StdCtrls, Forms, Buttons, ComCtrls, ExtCtrls, CalcEditWithButton, ImgList,
    uUtils, uElevation, THDrawUtils, THButtons, THPanels, THLists;

type
  TMyMediumType = (
    mmtHardDisk = 0,
    mmtPartition = 1,
    mmtRemovable = 2,
    mmtFixed = 3,
    mmtRam = 4,
    mmtCDRom = 5,
    mmtImage = 6);

  TOpenDiskInfo = record
    Caption: string;
    Device: string;
    ReadOnly: boolean;
    MediumType: TMyMediumType;
    BytesPerSector,
      FirstSector,
      LastSector: int64;
    SectorsAtOnce: Int64;
  end;
  TOpenDiskInfos = array of TOpenDiskInfo;

  TdlgOpenDisk = class(TMTHForm)
    btnOK: TTHButton;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    btnReload: TTHButton;
    lvItems: TTHListView;
    Label1: TLabel;
    lbDrives: TLabel;
    pnFooter: TTHFooter;
    btnDefault: TTHButton;
    edCSec: TCalcEditWithButton;
    ImageList1: TImageList;
    Label3: TLabel;
    edFSec: TCalcEditWithButton;
    Panel1: TTHInfoBar;
    cbReadOnly: TCheckBox;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormActivate(Sender: TObject);
  private
    FEmpty: TTHEmptyState;
    procedure ShowEmptyState;
  published
    procedure FormDestroy(Sender: TObject);
    procedure btnReloadClick(Sender: TObject);
    procedure lvItemsSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvItemsDblClick(Sender: TObject);
    procedure btnDefaultClick(Sender: TObject);
  private
    FFirst: Boolean;
    FNoShow: Boolean;
    FInfos: TOpenDiskInfos;
    procedure ShowWaitMessage;
    procedure HideWaitMessage;
  public
    constructor Create(AOwner: TComponent; NoShow: Boolean); reintroduce;
    function GetSelected(var Offset: Int64): TOpenDiskInfo;
    function GetDisk(const sDrive: string; var Info: TOpenDiskInfo): boolean;
  end;

var
  dlgOpenDisk: TdlgOpenDisk;

implementation

uses uStrings, uDataConv;

{$R *.lfm}

const
  IOCTL_DISK_GET_DRIVE_LAYOUT = $7400C;
  IOCTL_DISK_GET_DRIVE_GEOMETRY = $70000;
  IOCTL_CDROM_GET_DRIVE_GEOMETRY = $2404C;
  IOCTL_STORAGE_GET_DEVICE_NUMBER = $2D1080;
  IOCTL_DISK_GET_LENGTH_INFO = $7405c;

type
  TSTORAGE_DEVICE_NUMBER = packed record
    DeviceType,
      DeviceNumber,
      PartitionNumber: DWORD;
  end;

  TPARTITION_INFORMATION = record
    StartingOffset: Int64;
    PartitionLength: Int64;
    HiddenSectors: DWORD;
    PartitionNumber: DWORD;
    PartitionType: Byte;
    BootIndicator: Boolean;
    RecognizedPartition: Boolean;
    RewritePartition: Boolean;
  end;

  TDRIVE_LAYOUT_INFORMATION = packed record
    PartitionCount: DWORD;
    Signature: DWORD;
    PartitionEntry: array[0..0] of TPARTITION_INFORMATION;
  end;
  PDRIVE_LAYOUT_INFORMATION = ^TDRIVE_LAYOUT_INFORMATION;

  TMediaType = (
    mtUnknown = 0, // Format is unknown
    mtF5_1Pt2_512, // 5.25", 1.2MB,  512 bytes/sector
    mtF3_1Pt44_512, // 3.5",  1.44MB, 512 bytes/sector
    mtF3_2Pt88_512, // 3.5",  2.88MB, 512 bytes/sector
    mtF3_20Pt8_512, // 3.5",  20.8MB, 512 bytes/sector
    mtF3_720_512, // 3.5",  720KB,  512 bytes/sector
    mtF5_360_512, // 5.25", 360KB,  512 bytes/sector
    mtF5_320_512, // 5.25", 320KB,  512 bytes/sector
    mtF5_320_1024, // 5.25", 320KB,  1024 bytes/sector
    mtF5_180_512, // 5.25", 180KB,  512 bytes/sector
    mtF5_160_512, // 5.25", 160KB,  512 bytes/sector
    mtRemovableMedia, // Removable media other than floppy
    mtFixedMedia, // Fixed hard disk media
    mtF3_120M_512, // 3.5", 120M Floppy
    mtF3_640_512, // 3.5" ,  640KB,  512 bytes/sector
    mtF5_640_512, // 5.25",  640KB,  512 bytes/sector
    mtF5_720_512, // 5.25",  720KB,  512 bytes/sector
    mtF3_1Pt2_512, // 3.5" ,  1.2Mb,  512 bytes/sector
    mtF3_1Pt23_1024, // 3.5" ,  1.23Mb, 1024 bytes/sector
    mtF5_1Pt23_1024, // 5.25",  1.23MB, 1024 bytes/sector
    mtF3_128Mb_512, // 3.5" MO 128Mb   512 bytes/sector
    mtF3_230Mb_512, // 3.5" MO 230Mb   512 bytes/sector
    mtF8_256_128, // 8",     256KB,  128 bytes/sector
    mtF3_200Mb_512, // 3.5",   200M Floppy (HiFD)

    mtDDS_4mm = $20, // Tape - DAT DDS1,2,... (all vendors)
    mtMiniQic, // Tape - miniQIC Tape
    mtTravan, // Tape - Travan TR-1,2,3,...
    mtQIC, // Tape - QIC
    mtMP_8mm, // Tape - 8mm Exabyte Metal Particle
    mtAME_8mm, // Tape - 8mm Exabyte Advanced Metal Evap
    mtAIT1_8mm, // Tape - 8mm Sony AIT
    mtDLT, // Tape - DLT Compact IIIxt, IV
    mtNCTP, // Tape - Philips NCTP
    mtIBM_3480, // Tape - IBM 3480
    mtIBM_3490E, // Tape - IBM 3490E
    mtIBM_Magstar_3590, // Tape - IBM Magstar 3590
    mtIBM_Magstar_MP, // Tape - IBM Magstar MP
    mtSTK_DATA_D3, // Tape - STK Data D3
    mtSONY_DTF, // Tape - Sony DTF
    mtDV_6mm, // Tape - 6mm Digital Video
    mtDMI, // Tape - Exabyte DMI and compatibles
    mtSONY_D2, // Tape - Sony D2S and D2L
    mtCLEANER_CARTRIDGE, // Cleaner - All Drive types that support Drive Cleaners
    mtCD_ROM, // Opt_Disk - CD
    mtCD_R, // Opt_Disk - CD-Recordable (Write Once)
    mtCD_RW, // Opt_Disk - CD-Rewriteable
    mtDVD_ROM, // Opt_Disk - DVD-ROM
    mtDVD_R, // Opt_Disk - DVD-Recordable (Write Once)
    mtDVD_RW, // Opt_Disk - DVD-Rewriteable
    mtMO_3_RW, // Opt_Disk - 3.5" Rewriteable MO Disk
    mtMO_5_WO, // Opt_Disk - MO 5.25" Write Once
    mtMO_5_RW, // Opt_Disk - MO 5.25" Rewriteable (not LIMDOW)
    mtMO_5_LIMDOW, // Opt_Disk - MO 5.25" Rewriteable (LIMDOW)
    mtPC_5_WO, // Opt_Disk - Phase Change 5.25" Write Once Optical
    mtPC_5_RW, // Opt_Disk - Phase Change 5.25" Rewriteable
    mtPD_5_RW, // Opt_Disk - PhaseChange Dual Rewriteable
    mtABL_5_WO, // Opt_Disk - Ablative 5.25" Write Once Optical
    mtPINNACLE_APEX_5_RW, // Opt_Disk - Pinnacle Apex 4.6GB Rewriteable Optical
    mtSONY_12_WO, // Opt_Disk - Sony 12" Write Once
    mtPHILIPS_12_WO, // Opt_Disk - Philips/LMS 12" Write Once
    mtHITACHI_12_WO, // Opt_Disk - Hitachi 12" Write Once
    mtCYGNET_12_WO, // Opt_Disk - Cygnet/ATG 12" Write Once
    mtKODAK_14_WO, // Opt_Disk - Kodak 14" Write Once
    mtMO_NFR_525, // Opt_Disk - Near Field Recording (Terastor)
    mtNIKON_12_RW, // Opt_Disk - Nikon 12" Rewriteable
    mtIOMEGA_ZIP, // Mag_Disk - Iomega Zip
    mtIOMEGA_JAZ, // Mag_Disk - Iomega Jaz
    mtSYQUEST_EZ135, // Mag_Disk - Syquest EZ135
    mtSYQUEST_EZFLYER, // Mag_Disk - Syquest EzFlyer
    mtSYQUEST_SYJET, // Mag_Disk - Syquest SyJet
    mtAVATAR_F2, // Mag_Disk - 2.5" Floppy
    mtMP2_8mm, // Tape - 8mm Hitachi
    mtDST_S, // Ampex DST Small Tapes
    mtDST_M, // Ampex DST Medium Tapes
    mtDST_L, // Ampex DST Large Tapes
    mtVXATape_1, // Ecrix 8mm Tape
    mtVXATape_2, // Ecrix 8mm Tape
    mtSTK_9840, // STK 9840
    mtLTO_Ultrium, // IBM, HP, Seagate LTO Ultrium
    mtLTO_Accelis, // IBM, HP, Seagate LTO Accelis
    mtDVD_RAM, // Opt_Disk - DVD-RAM
    mtAIT_8mm, // AIT2 or higher
    mtADR_1, // OnStream ADR Mediatypes
    mtADR_2,
    mtSTK_9940 // STK 9940
    );

  TDISK_GEOMETRY = record
    Cylinders: Int64;
    MediaType: TMediaType;
    TracksPerCylinder: DWord;
    SectorsPerTrack: DWord;
    BytesPerSector: DWord;
  end;

  TPartitionType = Byte;

  TPartitionInfo = record
    Start,
      Size: Int64;
    PartitionNumber: Integer;
    PartitionType: TPartitionType;
    Bootable: Boolean;
  end;

  TPartitionInfos = array of TPartitionInfo;

  TDriveInfo = record
    DeviceName: array[0..255] of Char;
      BytesPerSector: Cardinal;
    Size: int64;
    MediumType: TMyMediumType;
    PartitionCount: Integer;
    Partitions: TPartitionInfos;
  end;

var
  FSizeCache: TStrings = nil;



function GetDriveInfo(const ADevice: string; const IsCDRom, IsSingleDrive:
  Boolean;
  var Info: TDriveInfo): Boolean;

  function CheckSize(const hDev: THandle; const CHS: int64): int64;
  var
    ibuf: int64;
    n: Cardinal;
  begin
    Result := CHS;
    iBuf := 0;
    if DeviceIOControl(hDev, IOCTL_DISK_GET_LENGTH_INFO, nil, 0, @ibuf,
      sizeof(ibuf), n, nil) and (n = sizeof(iBuf)) and (ibuf > CHS) then
        Result := iBuf;
  end;

var
  h: THandle;
  recGeo: TDISK_GEOMETRY;
  dwOut: Cardinal;
  p: PDRIVE_LAYOUT_INFORMATION;
  i: Integer;
begin
  Result := False;
  h := CreateFile(PChar(ADevice), GENERIC_READ, FILE_SHARE_READ or
    FILE_SHARE_WRITE, nil,
    OPEN_EXISTING, 0, 0);
  if h <> INVALID_HANDLE_VALUE then
  try
    if ((not ISCDROM) and DeviceIOControl(h, IOCTL_DISK_GET_DRIVE_GEOMETRY, nil,
      0, @recGeo, sizeof(recGeo), dwOut,
      nil)) or
      (ISCDRom and DeviceIOControl(h, IOCTL_CDROM_GET_DRIVE_GEOMETRY, nil, 0,
      @recGeo, sizeof(recGeo), dwOut,
      nil)) then
    begin
      Result := True;
      StrPLCopy(Info.DeviceName, ADevice, sizeof(Info.DeviceName) - 1);
      Info.BytesPerSector := recGeo.BytesPerSector;
      if ISCDROM then
        Info.MediumType := mmtCDRom
      else
        Info.MediumType := mmtHardDisk;
      Info.PartitionCount := 0;
      Info.Size := CheckSize(h, recGeo.Cylinders * recGeo.TracksPerCylinder *
        recGeo.SectorsPerTrack * Info.BytesPerSector);
      // get partition info
      if not (ISCDRom or IsSingleDrive) then
      begin
        GetMem(p, 4096);
        try
          if DeviceIOControl(h, IOCTL_DISK_GET_DRIVE_LAYOUT, nil, 0, p, 4096,
            dwOut, nil) then
          begin
            Info.PartitionCount := p^.PartitionCount;
            SetLength(Info.Partitions, Info.PartitionCount);
            if Info.PartitionCount > 0 then
              for i := 0 to Pred(Info.PartitionCount) do
              begin
                Info.Partitions[i].Start := p^.PartitionEntry[i].StartingOffset;
                Info.Partitions[i].Size := p^.PartitionEntry[i].PartitionLength;
                Info.Partitions[i].PartitionNumber :=
                  p^.PartitionEntry[i].PartitionNumber;
                Info.Partitions[i].PartitionType :=
                  TPartitionType(p^.PartitionEntry[i].PartitionType);
                Info.Partitions[i].Bootable :=
                  p^.PartitionEntry[i].BootIndicator;
              end;
          end;
        finally
          FreeMem(p);
        end;
      end;
    end
  finally
    CloseHandle(h);
  end;
end;

function FindDriveChar(const Disk, Part: integer; var Drive: char): boolean;
var
  b: set of 0..25;
  i: integer;
  h: THandle;
  rec: TSTORAGE_DEVICE_NUMBER;
  dwOut: Cardinal;
begin
  Result := False;
  if Disk > -1 then
  begin
    Integer(b) := GetLogicalDrives;
    for i := 0 to 25 do
      if (i in b) and (GetDriveType(PChar(Char(i + Ord('A')) + ':\')) =
        DRIVE_FIXED) then
      begin
        Drive := Char(i + Ord('A'));
        h := CreateFile(PChar('\\.\' + Drive + ':'), GENERIC_READ,
          FILE_SHARE_READ or
          FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
        if h <> INVALID_HANDLE_VALUE then
        try
          if DeviceIOControl(h, IOCTL_STORAGE_GET_DEVICE_NUMBER, nil, 0, @rec,
            sizeof(rec), dwOut, nil) then
          begin
            if (Int64(Disk) = Int64(rec.DeviceNumber)) and
               (Int64(Part) = Int64(rec.PartitionNumber)) then
            begin
              Result := True;
              Break;
            end;
          end;
        finally
          CloseHandle(h);
        end;
      end;
  end;
end;

function FindCDRomChar(const CDROM: integer; var Drive: char): boolean;
var
  b: set of 0..25;
  i: integer;
  h: THandle;
  rec: TSTORAGE_DEVICE_NUMBER;
  dwOut: Cardinal;
begin
  Result := False;
  if CDRom > -1 then
  begin
    Integer(b) := GetLogicalDrives;
    for i := 0 to 25 do
      if (i in b) and (GetDriveType(PChar(Char(i + Ord('A')) + ':\')) =
        DRIVE_CDROM) then
      begin
        Drive := Char(i + Ord('A'));
        h := CreateFile(PChar('\\.\' + Drive + ':'), GENERIC_READ,
          FILE_SHARE_READ or
          FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
        if h <> INVALID_HANDLE_VALUE then
        try
          if DeviceIOControl(h, IOCTL_STORAGE_GET_DEVICE_NUMBER, nil, 0, @rec,
            sizeof(rec), dwOut, nil) then
          begin
            if (Int64(CDROM) = Int64(rec.DeviceNumber)) then
            begin
              Result := True;
              Break;
            end;
          end;
        finally
          CloseHandle(h);
        end;
      end;
  end;
end;

procedure GetDriveInfos(var Result: TOpenDiskInfos);
var
  drive_num: Integer;
  drvI: TDriveInfo;
  sDriveChars: string;

  procedure _Add;
  var
    i: Integer;
    t_drv: char;
  begin
    SetLength(Result, Length(Result) + 1);
    Initialize(Result[Pred(Length(Result))]);
    with Result[Pred(Length(Result))] do
    begin
      MediumType := drvI.MediumType;
      Caption := drvI.DeviceName;
      Device := drvI.DeviceName;
      if (MediumType = mmtCDRom) and FindCDRomChar(drive_num, t_drv) then
        Caption := Format(STR_CDROM_DRIVE, [t_drv, Device]);
      BytesPerSector := drvI.BytesPerSector;
      FirstSector := 0;
      LastSector := (drvI.Size - BytesPerSector) div BytesPerSector;
      if drvI.PartitionCount > 0 then
        for i := 0 to Pred(drvI.PartitionCount) do
          if drvI.Partitions[i].PartitionNumber > 0 then
            with drvI.Partitions[i] do
            begin
              SetLength(Result, Length(Result) + 1);
              Initialize(Result[Pred(Length(Result))]);
              with Result[Pred(Length(Result))] do
              begin
                Device := drvI.DeviceName;
                if not FindDriveChar(drive_num, PartitionNumber, t_drv) then
                  Caption := Format(STR_DISK_PART, [Device, PartitionNumber])
                else
                begin
                  sDriveChars := sDriveChars + UpCase(t_drv);
                  Caption := Format(STR_DISK_PARTDRIVE, [t_drv, Device,
                    PartitionNumber]);
                end;
                MediumType := mmtPartition;
                BytesPerSector := drvI.BytesPerSector;
                FirstSector := Start div BytesPerSector;
                LastSector := (Start + Size - BytesPerSector) div
                  BytesPerSector;
              end;
            end;
    end;
    Finalize(drvI);
  end;

var
  b: set of 0..25;
  E: Cardinal;
  i: integer;
  __drt: UINT;
begin
  sDriveChars := '';
  E := SetErrorMode(SEM_FAILCRITICALERRORS);
  try
    Finalize(Result);
    Initialize(drvI);
    drive_num := -1;
    for drive_num := 0 to 255 do
      if GetDriveInfo(Format('\\.\PHYSICALDRIVE%d', [drive_num]), False, False,
        drvI) then
        _Add;
    for drive_num := 0 to 255 do
      if GetDriveInfo(Format('\\.\CDROM%d', [drive_num]), True, True, drvI) then
        _Add;
    Integer(b) := GetLogicalDrives;
    // fixed drives that are not listed yet
    for i := 0 to 25 do
      if (i in b) then
      begin
        __drt := GetDriveType(PChar(Char(i + Ord('A')) + ':\'));
        case __drt of
          DRIVE_FIXED: if Pos(Char(i + Ord('A')), sDriveChars) <> 0 then
              Continue;
          DRIVE_REMOVABLE, DRIVE_RAMDISK: ;
        else
          Continue;
        end;
        if GetDriveInfo(Format('\\.\%s:', [Char(i + Ord('A'))]), False, True,
          drvI) then
        begin
          case __drt of
            DRIVE_FIXED: drvI.MediumType := mmtFixed;
            DRIVE_REMOVABLE: drvI.MediumType := mmtRemovable;
            DRIVE_RAMDISK: drvI.MediumType := mmtRam;
          end;
          _Add;
        end;
      end;
  finally
    SetErrorMode(E);
  end;
end;

procedure TdlgOpenDisk.FormCreate(Sender: TObject);
begin
  edCSec.Value := DEF_SECTORS;
  FFirst := True;
  // the line icons of the strip (res/icons), in the order of the medium
  // types: hard disk, partition, removable, fixed, ram disk, cd-rom
  ImageList1.Clear;
  AddPngStripImages(ImageList1, 'MAIN_IMAGE_PNG', [68, 69, 72, 44, 70, 71]);
  Initialize(FInfos);
  if FNoShow then
    FormActivate(self);
end;

procedure TdlgOpenDisk.FormShow(Sender: TObject);
begin
  // makes the form higher: in OnShow, TTHThemedForm.DoShow aligns it after that
  if not IsElevated then
    AddElevationHint(self, STR_NEED_ADMIN_DISK);
end;

procedure TdlgOpenDisk.FormActivate(Sender: TObject);
var
  i: integer;
  cr: TCursor;
begin
  if FFirst then
  try
    cr := Screen_WaitCursor;
    ShowWaitMessage;
    try
      edCSec.Value := DEF_SECTORS;
      LvItems.Clear;
      GetDriveInfos(FInfos);
      if Bool(Length(FInfos)) then
        for i := 0 to Pred(Length(FInfos)) do
          with lvItems.Items.Add do
          begin
            Caption := FInfos[i].Caption;
            Data := Pointer(i);
            ImageIndex := Integer(FInfos[i].MediumType);
            SubItems.Add(Number2String(FInfos[i].LastSector -
              FInfos[i].FirstSector + 1));
            SubItems.Add(Number2String(FInfos[i].BytesPerSector));
          end;
    finally
      HideWaitMessage;
      Screen.Cursor := cr;
    end;
    ShowEmptyState;
  finally
    FFirst := False;
  end;
end;

procedure TdlgOpenDisk.ShowEmptyState;
begin
  // an empty list says why it is empty
  if FEmpty = nil then
  begin
    FEmpty := TTHEmptyState.Create(Self);
    FEmpty.Parent := lvItems.Parent;
    FEmpty.AnchorSideLeft.Control := lvItems;
    FEmpty.AnchorSideTop.Control := lvItems;
    FEmpty.AnchorSideRight.Control := lvItems;
    FEmpty.AnchorSideRight.Side := asrBottom;
    FEmpty.AnchorSideBottom.Control := lvItems;
    FEmpty.AnchorSideBottom.Side := asrBottom;
    FEmpty.Anchors := [akLeft, akTop, akRight, akBottom];
    // a hidden list passes its anchors on, but not its distances
    FEmpty.BorderSpacing.Right := lvItems.BorderSpacing.Right;
    FEmpty.BorderSpacing.Bottom := lvItems.BorderSpacing.Bottom;
  end;
  if IsElevated then
  begin
    FEmpty.Kind := ikInfo;
    FEmpty.Caption := STR_DISK_NONE_FOUND;
    FEmpty.Detail := '';
  end
  else
  begin
    FEmpty.Kind := ikWarning;
    FEmpty.Caption := STR_DISK_NONE_LISTED;
    FEmpty.Detail := STR_DISK_NEED_ADMIN;
  end;
  FEmpty.Visible := lvItems.Items.Count = 0;
  lvItems.Visible := not FEmpty.Visible;
  if FEmpty.Visible then
    FEmpty.BringToFront;
end;

procedure TdlgOpenDisk.FormDestroy(Sender: TObject);
begin
  Finalize(FInfos);
end;

function TdlgOpenDisk.GetSelected(var Offset: Int64): TOpenDiskInfo;
begin
  with lvItems do
    if Assigned(Selected) then
    begin
      Result := FInfos[PtrUInt(Selected.Data)];
      Result.SectorsAtOnce := edCSec.Value;
      Result.ReadOnly := cbReadOnly.Checked;
      Offset := edFSec.Value;
      if Offset < 0 then
        Offset := 0;
      if Result.SectorsAtOnce < 1 then
        Result.SectorsAtOnce := 1;
      with Result do
      begin
        if (Offset + FirstSector) > LastSector then
          Offset := LastSector - FirstSector;
        if SectorsAtOnce > ((LastSector - FirstSector) + 1) then
          SectorsAtOnce := (LastSector - FirstSector) + 1;
      end;
    end
    else
      Result.Device := '';
end;

constructor TdlgOpenDisk.Create(AOwner: TComponent; NoShow: Boolean);
begin
  inherited Create(AOwner);
  FNoShow := NoShow;
end;

function TdlgOpenDisk.GetDisk(const sDrive: string;
  var Info: TOpenDiskInfo): boolean;
var
  o: TListItem;
begin
  with lvItems do
  begin
    o := FindCaption(0, sDrive, False, True, True);
    Result := Assigned(o);
    if Result then
    begin
      Selected := o;
      Info := FInfos[PtrUInt(o.Data)];
      Info.SectorsAtOnce := 1;
      Info.ReadOnly := cbReadOnly.Checked;
    end;
  end;
end;

procedure TdlgOpenDisk.btnReloadClick(Sender: TObject);
begin
  FFirst := True;
  FormActivate(self);
  btnOK.Enabled := False;
end;

procedure TdlgOpenDisk.lvItemsSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  btnOK.Enabled := Selected and Assigned(lvItems.Selected);
end;

procedure TdlgOpenDisk.lvItemsDblClick(Sender: TObject);
begin
  btnOK.Enabled := Assigned(lvItems.Selected);
  if btnOK.Enabled then
    btnOK.Click;
end;

procedure TdlgOpenDisk.btnDefaultClick(Sender: TObject);
begin
  DEF_SECTORS := edCSec.Value;
  if DEF_SECTORS < 1 then
    DEF_SECTORS := 1;
  edCSec.Value := DEF_SECTORS;
end;

procedure TdlgOpenDisk.HideWaitMessage;
begin
  if Visible then
  begin
    Panel1.Visible := False;
    Update;
  end;
end;

procedure TdlgOpenDisk.ShowWaitMessage;
begin
  if Visible then
  begin
    Panel1.Visible := True;
    Update;
  end;
end;



initialization

finalization
  if FSizeCache <> nil then
    FreeAndNil(FSizeCache);

end.

