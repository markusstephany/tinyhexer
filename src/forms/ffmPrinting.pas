(*
  Tiny Hexer - dialog: print
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit ffmPrinting;

{$MODE DELPHI}

interface

uses
  uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls,
  Forms, uUtils, Math,
  Dialogs, THHexEditorEx, uMacro, StdCtrls,
  Buttons, ExtCtrls, ComCtrls, Printers, LclMetafile, THButtons, THFields, THPanels; // TMetaFile

type
  TPrintRange = (prAll, prCurrentPage, prSelection, prEditorView);

  TfmPrinting = class(TMTHForm)
    Panel2: TPanel;
    Panel4: TPanel;
    Label2: TLabel;
    ProgressBar1: TTHProgressBar;
    sbPreview: TScrollBox;
    imgPreview: TImage;
    Panel1: TPanel;
    btnPrevPage: TTHButton;
    lbPage: TLabel;
    btnNextPage: TTHButton;
    btnZoom: TTHButton;
    sbSettings: TScrollBox;
    pnMain: TPanel;
    lbPrinter: TTHHeading;
    hdOutput: TTHHeading;
    hdPage: TTHHeading;
    hdContent: TTHHeading;
    hdHeadFoot: TTHHeading;
    cbPrinter: TTHComboBox;
    btnPrinter: TTHButton;
    lbOrientation: TLabel;
    cbOrientation: TTHComboBox;
    lbCopies: TLabel;
    edCopies: TTHEdit;
    udCopies: TTHUpDown;
    lbPages: TLabel;
    cbPages: TTHComboBox;
    lbColorMode: TLabel;
    cbColorMode: TTHComboBox;
    btnMore: TTHButton;
    pnMore: TPanel;
    lbPaper: TLabel;
    cbPaper: TTHComboBox;
    lbHeadMargins: TLabel;
    lbMarginTop: TLabel;
    edMarginTop: TTHEdit;
    lbMarginBottom: TLabel;
    edMarginBottom: TTHEdit;
    lbMarginLeft: TLabel;
    edMarginLeft: TTHEdit;
    lbMarginRight: TLabel;
    edMarginRight: TTHEdit;
    lbFont: TLabel;
    edFont: TTHEdit;
    btnFont: TTHButton;
    cbHLSel: TCheckBox;
    cbRuler: TCheckBox;
    Label3: TLabel;
    edPageHeader: TTHEdit;
    Label4: TLabel;
    edPageFooter: TTHEdit;
    pnFooter: TTHFooter;
    btnPrint: TTHButton;
    btnCancel: TTHButton;
    btnHelp_1: TTHButton;
    FontDialog1: TFontDialog;
    procedure btnCancelClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure sbPreviewResize(Sender: TObject);
    procedure Panel1Resize(Sender: TObject);
    procedure cbPrinterSelect(Sender: TObject);
    procedure btnPrinterClick(Sender: TObject);
    procedure cbOrientationSelect(Sender: TObject);
    procedure edCopiesChange(Sender: TObject);
    procedure edCopiesExit(Sender: TObject);
    procedure cbPagesSelect(Sender: TObject);
    procedure cbColorModeSelect(Sender: TObject);
    procedure btnMoreClick(Sender: TObject);
    procedure cbPaperSelect(Sender: TObject);
    procedure btnFontClick(Sender: TObject);
    procedure cbHLSelClick(Sender: TObject);
    procedure cbRulerClick(Sender: TObject);
    procedure btnPageClick(Sender: TObject);
    procedure edPageHeaderChange(Sender: TObject);
    procedure edMarginTopChange(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure btnHelp_1Click(Sender: TObject);
    procedure btnZoomClick(Sender: TObject);
  private
    FEditor: TTHHexEditorEx;
    FMeta: TMetaFile;
    FSetting: Boolean;
    FAutoPrint: Boolean;
    FAutoError: TObject;   // of AutoPrint, for the caller
    FPage, FPages: Integer;
    FCopies: Integer;      // of the printer before the dialog
    FZoom: Word;
    FCancelPrinting: boolean;
    FPrinting: boolean;
    procedure FillPrinter;
    procedure RefreshPreview;
    function PageRange: TPrintRange;
    procedure SetControls;
    procedure SetImageBounds;
    procedure CreatePreview;
    procedure UMAutoPrint(var Msg: TMessage); message UM_AUTOPRINT;
    function DoPrint(const FromPage, ToPage: integer): Boolean;
  protected
    function WaitsForUser: Boolean; override;
  public
    procedure Prepare(AEditor: TTHHexEditorEx; AAutoPrint: Boolean);
    property AutoError: TObject read FAutoError;
  end;

var
  fmPrinting: TfmPrinting;

  // printing
{ PrintColors: the colours on paper (the light set of the editor), see
  TTHHexEditorEx.PrintColors }
procedure PrintPreview(Editor: TTHHexEditorEx; AutoPrint: Boolean;
  const PrintColors: string);

function PrinterAvailable: boolean;

implementation

uses
  THCallbacks, uStrings, THThemeEngine,
  THPrintGate, uPrinterChoice, THGdiColors, THThemeCore;

{ the result of the last StartDoc of the printer unit of the lcl }
var
  LastStartDoc: Integer = 1;

type
  TStartDoc = function(DC: HDC; Info: Pointer): Integer; stdcall;

var
  // the functions of gdi32 themselves, not through the import table of the
  // exe (which leads back to the watchers below)
  GdiStartDocA, GdiStartDocW: TStartDoc;

function WatchStartDocA(DC: HDC; Info: Pointer): Integer; stdcall;
begin
  try
    Result := GdiStartDocA(DC, Info);
    LastStartDoc := Result;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function WatchStartDocW(DC: HDC; Info: Pointer): Integer; stdcall;
begin
  try
    Result := GdiStartDocW(DC, Info);
    LastStartDoc := Result;
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{$R *.lfm}

function PrinterAvailable: boolean;
begin
  Result := Bool(Printer.Printers.Count);
end;

// printing

procedure PrintPreview(Editor: TTHHexEditorEx; AutoPrint: Boolean;
  const PrintColors: string);
var
  Error: TObject;
begin
  Editor.PrintColors := PrintColors;
  Error := nil;
  with TfmPrinting.Create(Application) do
  try
    Prepare(Editor, AutoPrint);
    ShowModal;
    Error := FAutoError;
  finally
    Free;
    Editor.PrintColors := '';
  end;
  // here a script gets it
  if Assigned(Error) then
    raise Error;
end;

{ TfmPrinting }

function TfmPrinting.WaitsForUser: Boolean;
begin
  // with AutoPrint it prints and closes by itself (UM_AUTOPRINT)
  Result := not FAutoPrint;
end;

procedure TfmPrinting.btnCancelClick(Sender: TObject);
begin
  if FPrinting then
    FCancelPrinting := True
  else
    Close;
end;

procedure TfmPrinting.Prepare(AEditor: TTHHexEditorEx; AAutoPrint: Boolean);

  procedure AddRange(const S: string; R: TPrintRange; Chosen: Boolean);
  begin
    cbPages.Items.AddObject(S, TObject(PtrInt(Ord(R))));
    if Chosen then
      cbPages.ItemIndex := cbPages.Items.Count - 1;
  end;

begin
  FEditor := AEditor;
  FAutoPrint := AAutoPrint;
  FSetting := True;
  try
    if not FAutoPrint then
    begin
      UpdatePrinterList;
      FCopies := Printer.Copies;
      if FCopies <> 1 then
        Printer.Copies := 1;
    end;
    FillPrinter;
    cbOrientation.Items.Add('Portrait');
    cbOrientation.Items.Add('Landscape');
    cbColorMode.Items.Add('Black and white');
    cbColorMode.Items.Add('Color');
    cbColorMode.Items.Add('Color with background');
    with FEditor.PrintOptions do
    begin
      AddRange('All pages', prAll, True);
      AddRange('Current page', prCurrentPage, False);
      if FEditor.SelCount > 0 then
        AddRange('Selection', prSelection, pfSelectionOnly in Flags);
      AddRange('Editor view', prEditorView, pfCurrentViewOnly in Flags);
    end;
  finally
    FSetting := False;
  end;
  btnMore.Width := btnMore.NeededWidth;
  RefreshPreview;
end;

procedure TfmPrinting.FormShow(Sender: TObject);
begin
  if FAutoPrint then
    PostMessage(Handle, UM_AUTOPRINT, 0, 0);
end;

{ the list of the printers and the papers of the current one }
procedure TfmPrinting.FillPrinter;
begin
  cbPrinter.Items.Assign(Printer.Printers);
  cbPrinter.ItemIndex := Printer.PrinterIndex;
  GetPrinterPapers(cbPaper.Items);
  cbPaper.Enabled := cbPaper.Items.Count > 0;
end;

procedure TfmPrinting.RefreshPreview;
begin
  SetControls;
  CreatePreview;
  SetImageBounds;
end;

function TfmPrinting.PageRange: TPrintRange;
begin
  if cbPages.ItemIndex < 0 then
    Result := prAll
  else
    Result := TPrintRange(PtrInt(cbPages.Items.Objects[cbPages.ItemIndex]));
end;

procedure TfmPrinting.SetControls;
begin
  with FEditor.PrintOptions do
  begin
    FSetting := True;
    try
      if pfMonochrome in Flags then
        cbColorMode.ItemIndex := 0
      else if pfUseBackgroundColor in Flags then
        cbColorMode.ItemIndex := 2
      else
        cbColorMode.ItemIndex := 1;
      if Printer.Orientation in [poLandscape, poReverseLandscape] then
        cbOrientation.ItemIndex := 1
      else
        cbOrientation.ItemIndex := 0;
      if cbPaper.Enabled then
        cbPaper.ItemIndex := cbPaper.Items.IndexOf(CurrentPrinterSettings.Paper);
      edCopies.Enabled := Printer.CanRenderCopies;
      udCopies.Enabled := edCopies.Enabled;
      if StrToIntDef(edCopies.Text, 0) <> Printer.Copies then
        udCopies.Position := Printer.Copies;
      if FEditor.UseEditorFontForPrinting then
        edFont.Text := Format('%s, %d', [FEditor.Font.Name, FEditor.Font.Size])
      else
        edFont.Text := Format('%s, %d', [FEditor.PrintFont.Name, FEditor.PrintFont.Size]);
      cbHLSel.Enabled := PageRange <> prSelection;
      cbHLSel.Checked := cbHLSel.Enabled and (pfSelectionBold in Flags);
      cbRuler.Enabled := feditor.ShowRuler;
      if not cbRuler.Enabled then
        cbRuler.Checked := False
      else
        cbRuler.Checked := pfIncludeRuler in Flags;

      edMarginTop.Text := IntToStr(MarginTop);
      edMarginLeft.Text := IntToStr(MarginLeft);
      edMarginRight.Text := IntToStr(MarginRight);
      edMarginBottom.Text := IntToStr(MarginBottom);

      try
        FPages := FEditor.PrintNumPages;
      except
        FPages := 1;
      end;
      if FPage > FPages then
        FPage := FPages;
      if FPage < 1 then
        FPage := 1;
      btnPrevPage.Enabled := FPages > 1;
      btnNextPage.Enabled := FPages > 1;
      lbPage.Caption := Format(STR_PR_NUMPG, [FPage, FPages]);

      edPageHeader.Text := PageHeader;
      edPageFooter.Text := PageFooter;
    finally
      FSetting := False;
    end;
  end;
end;

procedure TfmPrinting.FormCreate(Sender: TObject);
begin
  FZoom := 100;
  FPage := 1;
  FPages := 1;
  FCopies := 1;
  FMeta := nil;
  FSetting := False;
  FAutoPrint := False;
  sbPreview.DoubleBuffered := True;
  FCancelPrinting := False;
  FPrinting := False;
end;

procedure TfmPrinting.FormDestroy(Sender: TObject);
begin
  if Assigned(FMeta) then
    FMeta.Free;
  FMeta := nil;
  // the copies are only for this dialog, not for a script that prints later
  if Assigned(FEditor) and not FAutoPrint and (Printer.Copies <> FCopies) then
    Printer.Copies := FCopies;
end;

procedure TfmPrinting.SetImageBounds;
var
  LDblRatio: Single;
  LIntW, LIntH: Integer;
begin
  if Assigned(FMeta) then
  begin
    // get height/width ratio
    LDblRatio := FMeta.MMWidth / FMeta.MMHeight;
    // calc max bounds of image (depending on pnPreview.clientw/h)
    LIntW := sbPreview.Width - 16;
    LIntH := Round(LIntW / LDblRatio);
    if LIntH > (sbPreview.Height - 16) then
    begin
      LIntH := sbPreview.Height - 16;
      LIntW := Round(LIntH * LDblRatio);
    end;
    // calc zoom
    LIntW := LIntW * FZoom div 100;
    LIntH := LIntH * FZoom div 100;
    with imgPreview do
    begin
      Width := LIntW;
      Height := LIntH;
      // in the middle as long as it fits
      Left := Max(8, (sbPreview.ClientWidth - LIntW) div 2);
      Top := Max(8, (sbPreview.ClientHeight - LIntH) div 2);
      Picture.Bitmap.Width := 0;
      Picture.Bitmap.Height := 0;
      Picture.Bitmap.Width := LIntW;
      Picture.Bitmap.Height := LIntH;
      Picture.Bitmap.Canvas.StretchDraw(Rect(0, 0, LIntW, LIntH), FMeta);
      // the edge of the paper
      FrameColor(Picture.Bitmap.Canvas.Handle, Rect(0, 0, LIntW, LIntH), THTheme.Line);
    end;
  end;
end;

procedure TfmPrinting.CreatePreview;
begin
  if Assigned(FMeta) then
    FMeta.Free;
  try
    FMeta := FEditor.PrintPreview(FPage);
  except
    FMeta := nil;
    raise;
  end;
end;

procedure TfmPrinting.sbPreviewResize(Sender: TObject);
begin
  SetImageBounds;
end;

procedure TfmPrinting.Panel1Resize(Sender: TObject);
begin
  lbPage.Left := (Panel1.ClientWidth - lbPage.Width) div 2;
  btnPrevPage.Left := lbPage.Left - btnPrevPage.Width - 4;
  btnNextPage.Left := lbPage.Left + lbPage.Width + 4;
end;

procedure TfmPrinting.cbPrinterSelect(Sender: TObject);
var
  Old: string;
begin
  if FSetting then
    Exit;
  Old := Printer.PrinterName;
  try
    try
      ChoosePrinter(cbPrinter.Text);
      FillPrinter;
      RefreshPreview;
    except
      ChoosePrinter(Old);
      raise;
    end;
  finally
    if Printer.PrinterName = Old then
    begin
      FillPrinter;
      RefreshPreview;
    end;
  end;
end;

procedure TfmPrinting.btnPrinterClick(Sender: TObject);
begin
  if EditPrinterProperties(Handle) then
    RefreshPreview;
end;

procedure TfmPrinting.cbOrientationSelect(Sender: TObject);
var
  Old: TPrinterSettings;
  S: TPrinterSettings;
begin
  if FSetting then
    Exit;
  Old := CurrentPrinterSettings;
  S := Old;
  if cbOrientation.ItemIndex = 1 then
    S.Orientation := poLandscape
  else
    S.Orientation := poPortrait;
  if Sender = cbPaper then
    S.Paper := cbPaper.Text;
  try
    ApplyPrinterSettings(S);
    RefreshPreview;
  except
    // the margins may leave no line on the page
    ApplyPrinterSettings(Old);
    RefreshPreview;
    raise;
  end;
end;

procedure TfmPrinting.cbPaperSelect(Sender: TObject);
begin
  cbOrientationSelect(Sender);
end;

procedure TfmPrinting.edCopiesChange(Sender: TObject);
var
  N: Integer;
begin
  // while the form is loaded there is no editor yet
  if FSetting or not Assigned(FEditor) then
    Exit;
  N := StrToIntDef(edCopies.Text, 0);
  if N > 0 then
    Printer.Copies := N;
end;

procedure TfmPrinting.edCopiesExit(Sender: TObject);
begin
  edCopies.Text := IntToStr(Printer.Copies);
end;

procedure TfmPrinting.btnMoreClick(Sender: TObject);
begin
  pnMore.Top := pnMain.Height;
  pnMore.Visible := not pnMore.Visible;
  btnMore.Expanded := pnMore.Visible;
  if pnMore.Visible then
  begin
    btnMore.Caption := 'Fewer settings';
    sbSettings.VertScrollBar.Position := btnMore.Top - 8;
  end
  else
    btnMore.Caption := 'More settings';
  btnMore.Width := btnMore.NeededWidth;
end;

procedure TfmPrinting.btnFontClick(Sender: TObject);
begin
  with FontDialog1 do
  begin
    if FEditor.UseEditorFontForPrinting then
      Font.Assign(FEditor.Font)
    else
      Font.Assign(FEditor.PrintFont);
    if FontDialog1.Execute then
    begin
      FEditor.PrintFont := Font;
      SetControls;
      CreatePreview;
      SetImageBounds;
    end;
  end;
end;

procedure TfmPrinting.cbHLSelClick(Sender: TObject);
begin
  if FSetting then
    Exit;
  with FEditor.PrintOptions do
    if cbHLSel.Checked then
      Flags := Flags + [pfSelectionBold]
    else
      Flags := Flags - [pfSelectionBold];
  RefreshPreview;
end;

procedure TfmPrinting.cbColorModeSelect(Sender: TObject);
begin
  if FSetting then
    Exit;
  with FEditor.PrintOptions do
    case cbColorMode.ItemIndex of
      0: Flags := Flags + [pfMonochrome];
      1: Flags := Flags - [pfMonochrome, pfUseBackgroundColor];
      2: Flags := Flags - [pfMonochrome] + [pfUseBackgroundColor];
    end;
  RefreshPreview;
end;

procedure TfmPrinting.btnPageClick(Sender: TObject);
begin
  // from the last page to the first one and back
  FPage := (FPage - 1 + TComponent(Sender).Tag + FPages) mod FPages + 1;
  RefreshPreview;
end;

procedure TfmPrinting.cbPagesSelect(Sender: TObject);
begin
  if FSetting then
    Exit;
  with FEditor.PrintOptions do
  begin
    Flags := Flags - [pfSelectionOnly, pfCurrentViewOnly];
    case PageRange of
      prSelection: Flags := Flags + [pfSelectionOnly];
      prEditorView: Flags := Flags + [pfCurrentViewOnly];
    end;
  end;
  RefreshPreview;
end;

procedure TfmPrinting.edPageHeaderChange(Sender: TObject);
begin
  if FSetting then
    Exit;
  with FEditor.PrintOptions do
  begin
    PageHeader := edPageHeader.Text;
    PageFooter := edPageFooter.Text;
  end;
  RefreshPreview;
end;

procedure TfmPrinting.edMarginTopChange(Sender: TObject);
var
  LIntLeft,
    LIntTop,
    LIntRight,
    LIntBottom: Integer;
begin
  if FSetting or (TEdit(Sender).Text = '') then
    Exit;
  with FEditor.PrintOptions do
  begin
    // save in case of invalid values (no line per page)
    LIntLeft := MarginLeft;
    LIntTop := MarginTop;
    LIntRight := MarginRight;
    LIntBottom := MarginBottom;

    try
      MarginLeft := StrToIntDef(edMarginLeft.Text, MarginLeft);
      MarginTop := StrToIntDef(edMarginTop.Text, MarginTop);
      MarginRight := StrToIntDef(edMarginRight.Text, MarginRight);
      MarginBottom := StrToIntDef(edMarginBottom.Text, MarginBottom);
      SetControls;
      CreatePreview;
      SetImageBounds;
    except
      MarginLeft := LIntLeft;
      MarginTop := LIntTop;
      MarginRight := LIntRight;
      MarginBottom := LIntBottom;
      try
        SetControls;
        CreatePreview;
        SetImageBounds;
      except
        MarginLeft := 0;
        MarginTop := 0;
        MarginRight := 0;
        MarginBottom := 0;
        SetControls;
        CreatePreview;
        SetImageBounds;
      end;
      raise Exception.Create(STR_PR_INVMARGINS);
    end;
  end;
end;

procedure TfmPrinting.btnPrintClick(Sender: TObject);
var
  Done: Boolean;
begin
  if PageRange = prCurrentPage then
    Done := DoPrint(FPage, FPage)
  else
    Done := DoPrint(1, FPages);
  if Done then
    ModalResult := mrOK;
end;

procedure TfmPrinting.UMAutoPrint(var Msg: TMessage);
begin
  try
    btnPrintClick(btnPrint);
  except
    FAutoError := TObject(AcquireExceptionObject);
  end;
  ModalResult := mrOK;
end;

procedure TfmPrinting.btnHelp_1Click(Sender: TObject);
begin
  Help_Jump(self.ClassName)
end;

procedure TfmPrinting.btnZoomClick(Sender: TObject);
begin
  case FZoom of
    100: FZoom := 200;
    200: FZoom := 400;
  else
    FZoom := 100;
  end;
  btnZoom.Caption := Format('%d %%', [FZoom]);
  SetImageBounds;
end;

procedure TfmPrinting.cbRulerClick(Sender: TObject);
begin
  if FSetting then
    Exit;
  with FEditor.PrintOptions do
    if cbRuler.Checked then
      Flags := Flags + [pfIncludeRuler]
    else
      Flags := Flags - [pfIncludeRuler];
  RefreshPreview;
end;

{ False: cancelled }
function TfmPrinting.DoPrint(const FromPage, ToPage: integer): Boolean;

  procedure SetPrinting(DoPrint: boolean);

    procedure Recurse(Control: TWinControl);
    var
      i: integer;
    begin
      with Control do
        for i := 0 to Pred(ControlCount) do
          if (Controls[i] is TCustomPanel) or (Controls[i] is TScrollBox) then
            Recurse(TWinControl(Controls[i]))
          else if Controls[i].Tag <> 200 then
            Controls[i].Enabled := not DoPrint;
    end;

  begin
    Recurse(self);
    FPrinting := DoPrint;
    if not DoPrint then
    begin
      cbPaper.Enabled := cbPaper.Items.Count > 0;
      SetControls;
    end;
  end;

var
  LIntLoop: Integer;
begin
  Result := False;
  // the lcl does not look at the result of StartDoc: a "no" in the file
  // dialog of a pdf printer cancels the job, and nothing must be printed
  LastStartDoc := 1;
  BeginPrintJob(STR_PP_PRINTTITLE);
  if LastStartDoc <= 0 then
  begin
    Printer.Abort;
    Exit;
  end;
  FCancelPrinting := False;
  try
    SetPrinting(True);
    ProgressBar1.Min := FromPage;
    ProgressBar1.Max := ToPage;
    for LIntLoop := FromPage to ToPage do
    begin
      ProgressBar1.Position := LIntLoop;
      Label2.Caption := Format(STR_PP_PRINTING, [LIntLoop, ToPage]);
      Panel4.Visible := True;
      Process_Messages;
      if FCancelPrinting or IsEscOrMenuPressed then
        Exit;
      FEditor.Print(LIntLoop);
      if LIntLoop < ToPage then
        Printer.NewPage;
    end;
    Result := True;
  finally
    // cancelled or failed: nothing of it is printed
    if Result then
      Printer.EndDoc
    else if Printer.Printing then
      Printer.Abort;
    Panel4.Visible := False;
    SetPrinting(False);
  end;
end;


initialization
  GdiStartDocA := TStartDoc(GetProcAddress(GetModuleHandle('gdi32.dll'), 'StartDocA'));
  GdiStartDocW := TStartDoc(GetProcAddress(GetModuleHandle('gdi32.dll'), 'StartDocW'));
  if Assigned(GdiStartDocA) then
    RedirectImport(GetModuleHandle(nil), 'gdi32.dll', 'StartDocA', 0, @WatchStartDocA);
  if Assigned(GdiStartDocW) then
    RedirectImport(GetModuleHandle(nil), 'gdi32.dll', 'StartDocW', 0, @WatchStartDocW);

end.

