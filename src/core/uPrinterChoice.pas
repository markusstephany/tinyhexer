(*
  Tiny Hexer - choosing a printer and its settings
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the printer unit of the lcl starts with the defaults of the driver whenever
  a printer is opened: here orientation, copies and paper are taken along
*)
unit uPrinterChoice;

{$mode objfpc}{$H+}

interface

uses
  Windows, Classes, SysUtils, Printers;

type
  TPrinterSettings = record
    Orientation: TPrinterOrientation;
    Copies: Integer;
    Paper: string; // '': not known
  end;

function CurrentPrinterSettings: TPrinterSettings;
{ what the printer does not know is left as it is }
procedure ApplyPrinterSettings(const S: TPrinterSettings);

{ reads the list of printers again if it has changed, or always }
procedure UpdatePrinterList(Always: Boolean = False);

{ selects a printer and keeps the settings; if it can not be opened, the old
  one stays selected and the exception goes on }
procedure ChoosePrinter(const AName: string);

{ the papers of the printer, empty if the driver does not tell them }
procedure GetPrinterPapers(L: TStrings);

{ the dialog of the driver. False: cancelled }
function EditPrinterProperties(AOwner: HWND): Boolean;

implementation

uses
  OSPrinters, WinUtilPrn;

function DevModeOf(out DM: PDeviceModeW): Boolean;
begin
  DM := nil;
  if Printer.Printers.Count > 0 then
    DM := TPrinterDevice(Printer.Printers.Objects[Printer.PrinterIndex]).DevModeW;
  Result := DM <> nil;
end;

function CurrentPrinterSettings: TPrinterSettings;
begin
  Result.Orientation := Printer.Orientation;
  Result.Copies := Printer.Copies;
  try
    Result.Paper := Printer.PaperSize.PaperName;
  except
    // a driver without a list of papers
    on EPrinter do
      Result.Paper := '';
  end;
end;

procedure ApplyPrinterSettings(const S: TPrinterSettings);
var
  DM: PDeviceModeW;
  L: TStringList;
begin
  L := TStringList.Create;
  try
    GetPrinterPapers(L);
    if (S.Paper <> '') and (L.IndexOf(S.Paper) >= 0) then
      Printer.PaperSize.PaperName := S.Paper;
  finally
    L.Free;
  end;
  if Printer.CanRenderCopies then
    Printer.Copies := S.Copies;
  Printer.Orientation := S.Orientation;
  // the lcl sets the values but not that they are valid
  if DevModeOf(DM) then
    DM^.dmFields := DM^.dmFields or DM_ORIENTATION or DM_COPIES;
end;

procedure UpdatePrinterList(Always: Boolean);
var
  P: TWinPrinter;
  S: TPrinterSettings;
begin
  if not Always then
  begin
    P := TWinPrinter.Create;
    try
      Always := P.Printers.Text <> Printer.Printers.Text;
    finally
      P.Free;
    end;
  end;
  if not Always then
    Exit;
  if Printer.Printers.Count = 0 then
  begin
    Printer.Refresh;
    Exit;
  end;
  S := CurrentPrinterSettings;
  Printer.Refresh;
  if Printer.Printers.Count > 0 then
    ApplyPrinterSettings(S);
end;

procedure ChoosePrinter(const AName: string);
var
  S: TPrinterSettings;
begin
  if AName = Printer.PrinterName then
    Exit;
  S := CurrentPrinterSettings;
  try
    Printer.SetPrinter(AName);
  except
    // the lcl has closed the old one already; Refresh selects it again
    Printer.Refresh;
    ApplyPrinterSettings(S);
    raise;
  end;
  ApplyPrinterSettings(S);
end;

procedure GetPrinterPapers(L: TStrings);
begin
  L.Clear;
  if Printer.Printers.Count = 0 then
    Exit;
  try
    L.Assign(Printer.PaperSize.SupportedPapers);
  except
    on EPrinter do
      L.Clear;
  end;
end;

{ not AdvancedProperties of the lcl: its dialog does not belong to our window,
  and it keeps the old device context }
function EditPrinterProperties(AOwner: HWND): Boolean;
var
  H: THandle;
  N: UnicodeString;
  DM: PDeviceModeW;
begin
  Result := False;
  if not DevModeOf(DM) then
    Exit;
  N := UTF8Decode(Printer.PrinterName);
  if not OpenPrinterW(PWideChar(N), @H, nil) then
    raise EPrinter.Create(SysErrorMessage(GetLastError));
  try
    Result := DocumentPropertiesW(AOwner, H, PWideChar(N), DM, DM,
      DM_OUT_BUFFER or DM_IN_BUFFER or DM_IN_PROMPT) = IDOK;
  finally
    ClosePrinter(H);
  end;
  // closes the old device context
  Printer.Orientation := Printer.Orientation;
end;

end.
