(*
  Tiny Hexer - dialog: format for export and import
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgExport;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, SysUtils, Classes, Controls, Forms, StdCtrls,
  ExtCtrls, uFormats;

type
  TdlgExport = class(TMTHForm)
    lbFormat: TLabel;
    cbFormat: TTHGroupComboBox;
    cbSelection: TCheckBox;
    cbClip: TCheckBox;
    pnFooter: TTHFooter;
    btnOK: TTHButton;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    procedure cbFormatSelect(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
    procedure OptionClick(Sender: TObject);
  private
    FKinds: TFormatKinds;
    FHasSelection: Boolean;
    // as chosen, also while the format cannot do it
    FSelection, FClipboard: Boolean;
    FRows: array of Integer;     // the format of each line of the list, -1: a heading
    { the settings of every format on a page of its own, all at the same place: another
      format only shows another page, and what was entered is still there afterwards }
    FArea: TPanel;               // their place, always there and always as high: nil if no format has settings
    FPages: array of TPanel;
    FFields: array of array of TWinControl;
    FPage: Integer;              // the shown one, -1: none
    function NewPanel(AParent: TWinControl): TPanel;
    procedure MakePage(AIndex: Integer);
    procedure ShowOptions;
    procedure ShowPage(AIndex: Integer);
    function ValueOf(AFormat, ASetting: Integer): string;
    // False: a value is wrong, the user knows
    function TakeValues: Boolean;
  public
    procedure Init(const AKinds: TFormatKinds; AIndex: Integer; ASelection: Boolean);
    // -1: none
    function Format: Integer;
    procedure ChooseFormat(AIndex: Integer);
  end;

  // the same without the options
  TdlgImport = class(TdlgExport)
  protected
    procedure ShowFormHelp; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

{ False: cancelled. AIndex: the format, -1 for the first; ASelection on the way
  in: there is a selection. the settings are in Values of the kinds }
function AskExport(AKinds: TFormatKinds; var AIndex: Integer;
  var ASelection: Boolean; out AClipboard: Boolean): Boolean;
// AIndex -1: the user has to choose
function AskImport(const AKinds: TFormatKinds; var AIndex: Integer): Boolean;

implementation

uses
  Dialogs, Math, uUtils, uVclDialogs, uFormatSettings;

resourcestring
  STR_IMPORT_CAPTION = 'Import';
  STR_FORMATS_OTHER = 'Other';

{$R *.lfm}

const
  // the settings, with 96 dpi: two beside each other, the caption above the field
  PAGE_COLUMNS = 2;
  PAGE_GAP = 20;
  PAGE_ROW = 56;
  PAGE_FIELD = 20;
  PAGE_BELOW = 13; // below the field of the last row

function AskExport(AKinds: TFormatKinds; var AIndex: Integer;
  var ASelection: Boolean; out AClipboard: Boolean): Boolean;
begin
  AClipboard := False;
  with TdlgExport.Create(Application) do
  try
    Init(AKinds, AIndex, ASelection);
    Result := (ShowModal = mrOK) and (Format >= 0);
    if Result then
    begin
      AIndex := Format;
      ASelection := cbSelection.Checked;
      AClipboard := cbClip.Checked;
    end;
  finally
    Free;
  end;
end;

function AskImport(const AKinds: TFormatKinds; var AIndex: Integer): Boolean;
begin
  with TdlgImport.Create(Application) do
  try
    Init(AKinds, AIndex, False);
    Result := (ShowModal = mrOK) and (Format >= 0);
    if Result then
      AIndex := Format;
  finally
    Free;
  end;
end;

constructor TdlgImport.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Caption := STR_IMPORT_CAPTION;
  btnOK.Caption := STR_IMPORT_CAPTION;
  cbSelection.Visible := False;
  cbClip.Visible := False;
  // the footer moves up to the list
  ClientHeight := ClientHeight - (cbClip.Top - cbSelection.Top) * 2;
end;

procedure TdlgImport.ShowFormHelp;
begin
  Help_Jump('import');
end;

procedure TdlgExport.Init(const AKinds: TFormatKinds; AIndex: Integer;
  ASelection: Boolean);
var
  i, Rows: Integer;
  Grouped: Boolean;

  procedure Add(const S: string; AFormat: Integer);
  begin
    if AFormat < 0 then
      cbFormat.AddHeading(S)
    else
      cbFormat.Items.Add(S);
    SetLength(FRows, Length(FRows) + 1);
    FRows[High(FRows)] := AFormat;
  end;

begin
  FKinds := AKinds;
  FHasSelection := ASelection;
  FSelection := ASelection;
  FPage := -1;
  // the ones without a group are the last
  Grouped := (AKinds <> nil) and (AKinds[0].Group <> '');
  for i := 0 to High(AKinds) do
  begin
    if Grouped and ((i = 0) or not AnsiSameText(AKinds[i].Group, AKinds[i - 1].Group)) then
      if AKinds[i].Group = '' then
        Add(STR_FORMATS_OTHER, -1)
      else
        Add(AKinds[i].Group, -1);
    Add(AKinds[i].Title, i);
  end;
  SetLength(FPages, Length(AKinds));
  SetLength(FFields, Length(AKinds));
  if not (Self is TdlgImport) then
  begin
    // room for the format with the most settings: the dialog keeps its size
    Rows := 0;
    for i := 0 to High(AKinds) do
      Rows := Max(Rows, (Length(AKinds[i].Settings) + PAGE_COLUMNS - 1) div PAGE_COLUMNS);
    if Rows > 0 then
    begin
      FArea := NewPanel(Self);
      FArea.TabOrder := pnFooter.TabOrder;
      // DoShow puts the footer below it
      FArea.SetBounds(cbFormat.Left, cbClip.Top + Scale96ToForm(32), cbFormat.Width,
        Rows * Scale96ToForm(PAGE_ROW) - Scale96ToForm(PAGE_BELOW));
    end;
    for i := 0 to High(AKinds) do
      if AKinds[i].Settings <> nil then
        MakePage(i);
    ControlsAdded(Self);
    if AIndex < 0 then
      AIndex := 0;
  end;
  ChooseFormat(AIndex);
end;

function TdlgExport.NewPanel(AParent: TWinControl): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.BevelOuter := bvNone;
  Result.ParentColor := True;
  Result.Parent := AParent;
end;

procedure TdlgExport.MakePage(AIndex: Integer);
var
  Page: TPanel;
  Lb: TLabel;
  Field: TWinControl;
  i, X, Y, W: Integer;
  S: string;
begin
  Page := NewPanel(FArea);
  Page.Visible := False;
  Page.SetBounds(0, 0, FArea.Width, FArea.Height);
  FPages[AIndex] := Page;
  SetLength(FFields[AIndex], Length(FKinds[AIndex].Settings));
  W := (Page.Width - (PAGE_COLUMNS - 1) * Scale96ToForm(PAGE_GAP)) div PAGE_COLUMNS;
  for i := 0 to High(FFields[AIndex]) do
  begin
    X := (i mod PAGE_COLUMNS) * (W + Scale96ToForm(PAGE_GAP));
    Y := (i div PAGE_COLUMNS) * Scale96ToForm(PAGE_ROW);
    with FKinds[AIndex].Settings[i] do
    begin
      if Kind = skYesNo then
      begin
        Field := TCheckBox.Create(Self);
        Field.Parent := Page;
        TCheckBox(Field).Caption := Text;
        TCheckBox(Field).Checked := FKinds[AIndex].Values[i] = '1';
        // in line with the field beside it
        Field.SetBounds(X, Y + Scale96ToForm(PAGE_FIELD + 2), W, Scale96ToForm(19));
      end
      else
      begin
        Lb := TLabel.Create(Self);
        Lb.Parent := Page;
        Lb.ShowAccelChar := False;
        Lb.Caption := Text;
        Lb.SetBounds(X, Y, W, Lb.Height);
        if Kind = skChoice then
        begin
          Field := TTHComboBox.Create(Self);
          Field.Parent := Page;
          TTHComboBox(Field).Style := csDropDownList;
          for S in Choices do
            TTHComboBox(Field).Items.Add(S);
          TTHComboBox(Field).ItemIndex := TTHComboBox(Field).Items.IndexOf(FKinds[AIndex].Values[i]);
        end
        else
        begin
          Field := TTHEdit.Create(Self);
          Field.Parent := Page;
          TTHEdit(Field).TextHint := Hint;
          TTHEdit(Field).Text := FKinds[AIndex].Values[i];
        end;
        Field.SetBounds(X, Y + Scale96ToForm(PAGE_FIELD), W, cbFormat.Height);
        Lb.FocusControl := Field;
      end;
      Field.TabOrder := i;
      FFields[AIndex][i] := Field;
    end;
  end;
end;

function TdlgExport.ValueOf(AFormat, ASetting: Integer): string;
var
  Field: TWinControl;
begin
  Field := FFields[AFormat][ASetting];
  if Field is TCheckBox then
    Result := IntToStr(Ord(TCheckBox(Field).Checked))
  else if Field is TTHComboBox then
    Result := TTHComboBox(Field).Text
  else
    Result := TTHEdit(Field).Text;
end;

function TdlgExport.TakeValues: Boolean;
var
  i, n: Integer;
  S: string;
begin
  n := Format;
  Result := True;
  if FPages[n] = nil then
    Exit;
  for i := 0 to High(FFields[n]) do
  begin
    S := ValueOf(n, i);
    if not CheckSettingValue(FKinds[n].Settings[i], S) then
    begin
      MessageDlg(SettingError(FKinds[n].Settings[i], S), mtError, [mbOK], 0);
      if FFields[n][i].CanFocus then
        FFields[n][i].SetFocus;
      Exit(False);
    end;
    FKinds[n].Values[i] := S;
  end;
end;

function TdlgExport.Format: Integer;
begin
  Result := -1;
  if cbFormat.ItemIndex >= 0 then
    Result := FRows[cbFormat.ItemIndex];
end;

procedure TdlgExport.ChooseFormat(AIndex: Integer);
var
  i: Integer;
begin
  cbFormat.ItemIndex := -1;
  if AIndex >= 0 then
    for i := 0 to High(FRows) do
      if FRows[i] = AIndex then
        cbFormat.ItemIndex := i;
  ShowOptions;
end;

// the new page covers the old one before that goes: nothing empty is seen between them
procedure TdlgExport.ShowPage(AIndex: Integer);
var
  Before: Integer;
begin
  if AIndex = FPage then
    Exit;
  Before := FPage;
  FPage := AIndex;
  if (AIndex >= 0) and (FPages[AIndex] <> nil) then
  begin
    FPages[AIndex].BringToFront;
    FPages[AIndex].Visible := True;
  end;
  if (Before >= 0) and (FPages[Before] <> nil) then
    FPages[Before].Visible := False;
end;

// grayed: what the format cannot do
procedure TdlgExport.ShowOptions;
var
  i: Integer;
begin
  i := Format;
  btnOK.Enabled := i >= 0;
  cbSelection.Enabled := (i >= 0) and FHasSelection and FKinds[i].CanSelection;
  cbClip.Enabled := (i >= 0) and FKinds[i].CanClipboard;
  cbSelection.OnClick := nil;
  cbClip.OnClick := nil;
  cbSelection.Checked := cbSelection.Enabled and FSelection;
  cbClip.Checked := cbClip.Enabled and FClipboard;
  cbSelection.OnClick := OptionClick;
  cbClip.OnClick := OptionClick;
  ShowPage(i);
end;

procedure TdlgExport.OptionClick(Sender: TObject);
begin
  if Sender = cbSelection then
    FSelection := cbSelection.Checked
  else
    FClipboard := cbClip.Checked;
end;

procedure TdlgExport.cbFormatSelect(Sender: TObject);
begin
  ShowOptions;
end;

procedure TdlgExport.btnOKClick(Sender: TObject);
begin
  // the button has set ModalResult already
  if not TakeValues then
    ModalResult := mrNone;
end;

end.
