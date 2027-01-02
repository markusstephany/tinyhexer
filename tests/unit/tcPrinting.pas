(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcPrinting;

{$mode delphi}

{ the print dialog and the choice of the printer. The tests need the printer
  "Microsoft Print to PDF": it prints into a file of the temp folder, never on
  paper. Without it they do nothing }

interface

uses
  Windows, SysUtils, Classes, Forms, Printers, fpcunit, testregistry;

type
  TTestPrinting = class(TTestCase)
  private
    FOldPrinter: string;
    function PdfPrinter: Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SettingsTakenAlong;
    procedure UnknownPrinterKeepsOld;
    procedure ListsAndOptions;
    procedure LandscapeTurnsPreview;
    procedure CopiesOnlyForTheDialog;
    procedure PrintsAndCloses;
    procedure ErrorAbortsJob;
    procedure AutoPrintKeepsError;
  end;

implementation

uses
  Controls, THHexEditorEx, THPrintGate, ffmPrinting, uPrinterChoice, uUtils;

const
  PDF = 'Microsoft Print to PDF';

type
  EGate = class(Exception);

procedure DenyPrint(const ATitle: string);
begin
  raise EGate.Create('denied');
end;

{ on a form that is never shown; freeing the form frees the editor }
function NewEditor(Size: Integer): TTHHexEditorEx;
var
  Host: TForm;
  M: TMemoryStream;
begin
  Host := TForm.CreateNew(nil);
  Host.SetBounds(-3000, -3000, 700, 400);
  Result := TTHHexEditorEx.Create(Host);
  Result.Parent := Host;
  Result.SetBounds(0, 0, 680, 360);
  Result.HandleNeeded;
  M := TMemoryStream.Create;
  try
    M.SetSize(Size);
    FillChar(M.Memory^, Size, $41);
    Result.LoadFromStream(M);
  finally
    M.Free;
  end;
end;

function TTestPrinting.PdfPrinter: Boolean;
begin
  Result := Printer.Printers.IndexOf(PDF) >= 0;
  if Result then
    ChoosePrinter(PDF);
end;

procedure TTestPrinting.SetUp;
begin
  FOldPrinter := '';
  if Printer.Printers.Count > 0 then
    FOldPrinter := Printer.PrinterName;
end;

procedure TTestPrinting.TearDown;
begin
  Printer.FileName := '';
  if FOldPrinter <> '' then
  begin
    ChoosePrinter(FOldPrinter);
    Printer.Orientation := poPortrait;
  end;
end;

procedure TTestPrinting.SettingsTakenAlong;
var
  L: TStringList;
  S: TPrinterSettings;
  P: string;
begin
  if not PdfPrinter then
    Exit;
  L := TStringList.Create;
  try
    GetPrinterPapers(L);
    AssertTrue('papers', L.Count > 1);
    S := CurrentPrinterSettings;
    P := S.Paper;
    // another one than the default
    if L[0] = P then
      S.Paper := L[1]
    else
      S.Paper := L[0];
    S.Orientation := poLandscape;
    ApplyPrinterSettings(S);
    // opens the printer again, the lcl starts with the defaults of the driver
    UpdatePrinterList(True);
    AssertEquals('paper', S.Paper, CurrentPrinterSettings.Paper);
    AssertTrue('orientation', Printer.Orientation = poLandscape);
    S.Paper := P;
    ApplyPrinterSettings(S);
    S.Paper := 'no such paper';
    ApplyPrinterSettings(S);
    AssertEquals('unknown paper', P, CurrentPrinterSettings.Paper);
  finally
    L.Free;
  end;
end;

procedure TTestPrinting.UnknownPrinterKeepsOld;
var
  Raised: Boolean;
begin
  if not PdfPrinter then
    Exit;
  Printer.Orientation := poLandscape;
  Raised := False;
  try
    ChoosePrinter('no such printer');
  except
    on EPrinter do
      Raised := True;
  end;
  AssertTrue('raised', Raised);
  AssertEquals(PDF, Printer.PrinterName);
  AssertTrue('orientation', Printer.Orientation = poLandscape);
  AssertTrue('usable', Printer.PageWidth > 0);
end;

procedure TTestPrinting.ListsAndOptions;
var
  E: TTHHexEditorEx;
  F: TfmPrinting;
begin
  if not PdfPrinter then
    Exit;
  E := NewEditor(20000);
  F := TfmPrinting.Create(nil);
  try
    E.PrintOptions.Flags := [pfMonochrome];
    F.Prepare(E, False);
    AssertEquals('printer', PDF, F.cbPrinter.Text);
    AssertEquals('without a selection', 3, F.cbPages.Items.Count);
    AssertEquals('All pages', F.cbPages.Text);
    AssertEquals('Black and white', F.cbColorMode.Text);
    AssertTrue('paper', F.cbPaper.ItemIndex >= 0);
    F.cbColorMode.ItemIndex := 2;
    F.cbColorModeSelect(F.cbColorMode);
    AssertTrue('background', E.PrintOptions.Flags = [pfUseBackgroundColor]);
    F.cbColorMode.ItemIndex := 1;
    F.cbColorModeSelect(F.cbColorMode);
    AssertTrue('colours', E.PrintOptions.Flags = []);
    F.cbColorMode.ItemIndex := 0;
    F.cbColorModeSelect(F.cbColorMode);
    AssertTrue('mono', E.PrintOptions.Flags = [pfMonochrome]);
    F.cbPages.ItemIndex := 2;
    F.cbPagesSelect(F.cbPages);
    AssertTrue('view', E.PrintOptions.Flags = [pfMonochrome, pfCurrentViewOnly]);
    F.cbPages.ItemIndex := 0;
    F.cbPagesSelect(F.cbPages);
    AssertTrue('all', E.PrintOptions.Flags = [pfMonochrome]);
    AssertTrue('page 1', Pos('Page 1 of ', F.lbPage.Caption) = 1);
    F.btnPageClick(F.btnNextPage);
    AssertTrue('page 2', Pos('Page 2 of ', F.lbPage.Caption) = 1);
    F.btnPageClick(F.btnPrevPage);
    F.btnPageClick(F.btnPrevPage);
    AssertEquals('last page', Format('Page %d of %0:d', [E.PrintNumPages]), F.lbPage.Caption);
    AssertFalse(F.pnMore.Visible);
    F.btnMoreClick(F.btnMore);
    AssertTrue('more', F.pnMore.Visible);
    AssertTrue('the arrow', F.btnMore.Expanded);
    FreeAndNil(F);
    // with a selection it is in the list, and chosen if it was the last time
    E.SelStart := 16;
    E.SelEnd := 47;
    E.PrintOptions.Flags := [pfMonochrome, pfSelectionOnly];
    F := TfmPrinting.Create(nil);
    F.Prepare(E, False);
    AssertEquals('with a selection', 4, F.cbPages.Items.Count);
    AssertEquals('Selection', F.cbPages.Text);
    AssertFalse('nothing to highlight', F.cbHLSel.Enabled);
  finally
    F.Free;
    E.Owner.Free;
  end;
end;

procedure TTestPrinting.LandscapeTurnsPreview;
var
  E: TTHHexEditorEx;
  F: TfmPrinting;
begin
  if not PdfPrinter then
    Exit;
  Printer.Orientation := poPortrait;
  E := NewEditor(2000);
  F := TfmPrinting.Create(nil);
  try
    F.Prepare(E, False);
    AssertTrue('upright', F.imgPreview.Height > F.imgPreview.Width);
    F.cbOrientation.ItemIndex := 1;
    F.cbOrientationSelect(F.cbOrientation);
    AssertTrue('lying', F.imgPreview.Width > F.imgPreview.Height);
    AssertTrue(Printer.PageWidth > Printer.PageHeight);
  finally
    F.Free;
    E.Owner.Free;
  end;
end;

procedure TTestPrinting.CopiesOnlyForTheDialog;
var
  E: TTHHexEditorEx;
  F: TfmPrinting;
begin
  if not PdfPrinter then
    Exit;
  E := NewEditor(100);
  F := TfmPrinting.Create(nil);
  try
    F.Prepare(E, False);
    AssertEquals('1', F.edCopies.Text);
    F.edCopies.Text := '3';
    F.edCopiesChange(F.edCopies);
    AssertEquals('set', 3, Printer.Copies);
    F.edCopies.Text := '';
    F.edCopiesChange(F.edCopies);
    AssertEquals('empty', 3, Printer.Copies);
    F.edCopiesExit(F.edCopies);
    AssertEquals('3', F.edCopies.Text);
    FreeAndNil(F);
    AssertEquals('a later script prints one', 1, Printer.Copies);
  finally
    F.Free;
    E.Owner.Free;
  end;
end;

procedure TTestPrinting.PrintsAndCloses;
var
  E: TTHHexEditorEx;
  F: TfmPrinting;
  N: string;
  i: Integer;
begin
  if not PdfPrinter then
    Exit;
  N := GetTempDir + 'th_print_' + IntToStr(GetCurrentProcessId) + '.pdf';
  DeleteFile(PChar(N));
  E := NewEditor(8000);
  F := TfmPrinting.Create(nil);
  try
    F.Prepare(E, False);
    Printer.FileName := N;
    F.btnPrintClick(F.btnPrint);
    AssertEquals('closes', mrOK, F.ModalResult);
    AssertFalse('finished', Printer.Printing);
    AssertTrue('usable again', F.cbPrinter.Enabled);
    // the spooler writes it
    for i := 1 to 100 do
      if FileExists(N) then
        Break
      else
        Sleep(100);
    AssertTrue('file', FileExists(N));
  finally
    F.Free;
    E.Owner.Free;
    for i := 1 to 50 do
      if DeleteFile(PChar(N)) or not FileExists(N) then
        Break
      else
        Sleep(100);
  end;
end;

procedure TTestPrinting.ErrorAbortsJob;
var
  E: TTHHexEditorEx;
  F: TfmPrinting;
  N: string;
  Raised: Boolean;
begin
  if not PdfPrinter then
    Exit;
  N := GetTempDir + 'th_printerr_' + IntToStr(GetCurrentProcessId) + '.pdf';
  E := NewEditor(8000);
  F := TfmPrinting.Create(nil);
  try
    F.Prepare(E, False);
    Printer.FileName := N;
    // no line has room on the page any more
    E.PrintOptions.MarginTop := 2000;
    Raised := False;
    try
      F.btnPrintClick(F.btnPrint);
    except
      on Exception do
        Raised := True;
    end;
    AssertTrue('told', Raised);
    AssertFalse('job gone', Printer.Printing);
    AssertEquals('stays open', mrNone, F.ModalResult);
    AssertTrue('usable again', F.cbPrinter.Enabled);
  finally
    F.Free;
    E.Owner.Free;
    DeleteFile(PChar(N));
  end;
end;

{ CMD.FilePrint 1: the dialog closes by itself, the script gets the error }
procedure TTestPrinting.AutoPrintKeepsError;
var
  E: TTHHexEditorEx;
  F: TfmPrinting;
  Old: procedure(const ATitle: string);
begin
  if not PdfPrinter then
    Exit;
  Old := OnPrintGate;
  E := NewEditor(100);
  F := TfmPrinting.Create(nil);
  try
    OnPrintGate := @DenyPrint;
    F.Prepare(E, True);
    F.HandleNeeded;
    F.Perform(UM_AUTOPRINT, 0, 0);
    AssertEquals('closes', mrOK, F.ModalResult);
    AssertTrue('error', F.AutoError is EGate);
    F.AutoError.Free;
  finally
    OnPrintGate := Old;
    F.Free;
    E.Owner.Free;
  end;
end;

initialization
  RegisterTest(TTestPrinting);
end.
