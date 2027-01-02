(*
  Tiny Hexer - module "highlight values": its page in the settings
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fraHighlights;

{$mode delphi}

interface

uses
  THButtons, THLists, THThemeCore, Windows, Classes, Graphics, Controls, Forms,
  StdCtrls, ExtCtrls, ComCtrls, THHexEditor, THHexEditorEx, THColorPicker,
  uHighlights, uSettingsPages;

type
  THighlightSettings = class(TSettingsPage)
    Label1: TLabel;
    lvItems: TTHListView;
    btnUp: TTHButton;
    btnDown: TTHButton;
    btnDelete: TTHButton;
    btnClear: TTHButton;
    btnNew: TTHButton;
    Label3: TLabel;
    Label4: TLabel;
    cbFore: TTHColorPicker;
    cbBack: TTHColorPicker;
    Label2: TLabel;
    pnHex: TPanel;
    lbHeadKind: TLabel;
    pnKind: TPanel;
    rbSequence: TRadioButton;
    rbAny: TRadioButton;
    lbHeadPane: TLabel;
    pnPane: TPanel;
    rbBothPanes: TRadioButton;
    rbHexPane: TRadioButton;
    rbCharPane: TRadioButton;
    cbBold: TCheckBox;
    btnOpen: TTHButton;
    btnSave: TTHButton;
    procedure lvItemsPaintItem(Sender: TObject; Index: Integer;
      const Rect: TRect);
    procedure lvItemsClick(Sender: TObject);
    procedure lvItemsSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
      Selected: Boolean);
    procedure btnUpClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure cbForeSelect(Sender: TObject);
    procedure cbBackSelect(Sender: TObject);
    procedure edHexChange(Sender: TObject);
    procedure rbKindClick(Sender: TObject);
    procedure rbPaneClick(Sender: TObject);
    procedure cbBoldClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
  private
    edHex: TTHHexEditorEx;
    FBefore: THighlights;
    FCanChange: boolean;
    procedure SetHighLights(const H: THighLights);
    procedure GetHighLights(var H: THighLights);
    procedure SetControls;
    procedure SetHexerColors;
    procedure ThemePreview;
    // of the preview, for a value without own color
    function EditorFore: TColor;
    function EditorBack: TColor;
    function AddListItem(const s: string): integer;
    procedure DeleteListItem(const Index: integer);
  public
    destructor Destroy; override;
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    class function Help: string; override;
    class function Available: Boolean; override;
    procedure Fill; override;
    procedure Apply; override;
    procedure ThemeChanged; override;
  end;

implementation

uses
  SysUtils;

{$R *.lfm}

{ the preview has the colours of the current editor, without one those of the
  design, the selected item its own ones over them; SetHighLights selected item 0 before the dialog is shown }
function THighlightSettings.EditorFore: TColor;
begin
  if ValueHighlights.Host.CurrentEditor <> nil then
    Result := ValueHighlights.Host.CurrentEditor.Font.Color
  else
    Result := EditorColorTable(THThemeDark)[ecFont];
end;

function THighlightSettings.EditorBack: TColor;
begin
  if ValueHighlights.Host.CurrentEditor <> nil then
    Result := ValueHighlights.Host.CurrentEditor.Colors.Background
  else
    Result := EditorColorTable(THThemeDark)[ecBackground];
end;

procedure THighlightSettings.ThemePreview;
begin
  if edHex = nil then
    Exit;
  edHex.UseThemeColors;
  if ValueHighlights.Host.CurrentEditor <> nil then
    edHex.Colors.Assign(ValueHighlights.Host.CurrentEditor.Colors);
  edHex.Font.Color := EditorFore;
  if (lvItems <> nil) and (lvItems.ItemIndex > -1) then
    SetHexerColors;
  edHex.Invalidate;
end;

procedure THighlightSettings.ThemeChanged;
begin
  ThemePreview;
end;

resourcestring
  STR_PAGE = 'Highlighted values';
  STR_SAVE_TITLE = 'Save highlight definitions';
  STR_OPEN_TITLE = 'Open highlight definitions';
  STR_FILTER = 'Highlight definitions (*.hlt)|*.hlt|All files (*.*)|*.*';

type
  PHighlightRec = ^THighlightRec;
  THighlightRec = record
    Fore: Cardinal;
    Back: Cardinal;
    Kind: THighlightPatternKind;
    Pane: THighlightPane;
    Bold: Boolean;
  end;

function SameHighlights(const A, B: THighlights): Boolean;
var
  i: Integer;
begin
  Result := Length(A) = Length(B);
  for i := 0 to High(A) do
    Result := Result and (A[i].Pattern = B[i].Pattern) and (A[i].Fore = B[i].Fore)
      and (A[i].Back = B[i].Back) and (A[i].Kind = B[i].Kind)
      and (A[i].Pane = B[i].Pane) and (A[i].Bold = B[i].Bold);
end;

{ THighlightSettings }

procedure THighlightSettings.GetHighLights(var H: THighLights);
var
  i, k: integer;
  j: Int64;
  sIn, sOut: string;
begin
  Finalize(H);
  H := nil;
  with lvItems.Items do
    if Bool(Count) then
      for i := 0 to Pred(Count) do
        if Trim(Item[i].Caption) <> '' then
          with PHighLightRec(lvItems.Items[i].Data)^ do
          begin
            k := Length(H);
            SetLength(H,k+1);
            sIn := Item[i].Caption;
            SetLength(sOut, Length(sIn));
            ConvertHexToBin(PChar(sIn), PChar(sOut), Length(sIn), False, j);
            if j = 0 then
            begin
              SetLength(H, k);
              Continue;
            end;
            SetString(H[k].Pattern, PChar(sOut), j);
            H[k].Fore := Fore;
            H[k].Back := Back;
            H[k].Kind := Kind;
            H[k].Pane := Pane;
            H[k].Bold := Bold;
          end;
end;

procedure THighlightSettings.SetHighLights(const H: THighLights);
var
  i, j: integer;
  s: string;
begin
  if Bool(lvItems.Items.Count) then
    for i := Pred(lvItems.Items.Count) downto 0
    do
      DeleteListItem(i);
  if Bool(Length(H)) then
  begin
    for i := 0 to Pred(Length(H)) do
    begin
      s := '';
      with H[i] do
        if Length(Pattern) > 0 then
          for j := 1 to Length(Pattern) do
            s := s+IntToHex(Ord(Pattern[j]),2)+' ';
      with PHighLightRec(lvItems.Items[AddListItem(s)].Data)^ do
      begin
        Fore := H[i].Fore;
        Back := H[i].Back;
        Pane := H[i].Pane;
        Kind := H[i].Kind;
        Bold := H[i].Bold;
      end;
    end;
    lvItems.ItemIndex := 0;
  end;
  SetControls;
end;

class function THighlightSettings.PageName: string;
begin
  Result := PAGE_HIGHLIGHTS;
end;

class function THighlightSettings.Title: string;
begin
  Result := STR_PAGE;
end;

class function THighlightSettings.Group: TSettingsGroup;
begin
  Result := sgSearch;
end;

class function THighlightSettings.Place: Integer;
begin
  Result := 40;
end;

class function THighlightSettings.Help: string;
begin
  Result := 'TdlgSetHighlightValues';
end;

// a module that failed is not there
class function THighlightSettings.Available: Boolean;
begin
  Result := ValueHighlights <> nil;
end;

// the editor measures its font, for that it needs the window
procedure THighlightSettings.Fill;
begin
  edHex := TTHHexEditorEx.Create(Self);
  edHex.Parent := pnHex;
  edHex.Align := alClient;
  edHex.Font.Name := 'Consolas';
  edHex.Font.Height := pnHex.Scale96ToFont(-13);
  edHex.BytesPerRow := 8;
  edHex.BytesPerColumn := 1;
  edHex.OffsetFormat := '2!10:|';
  edHex.Colors.Grid := clBtnFace;
  edHex.FocusFrame := True;
  edHex.DrawGridLines := True;
  edHex.DrawGutter3D := False;
  edHex.MaxUndo := 1;
  edHex.InsertMode := True;
  edHex.OnChange := edHexChange;
  FCanChange := True;
  SetHighLights(ValueHighlights.Items);
  GetHighLights(FBefore);
end;

// unchanged: they stay switched off if they are
procedure THighlightSettings.Apply;
var
  H: THighlights;
begin
  GetHighLights(H);
  if not SameHighlights(H, FBefore) then
    ValueHighlights.SetItems(H);
end;

procedure THighlightSettings.lvItemsPaintItem(Sender: TObject;
  Index: Integer; const Rect: TRect);
var
  f,b: cardinal;
  s: string;
  R: TRect;
begin
  // the item may be drawn before its data is set (AddListItem)
  if lvItems.Items[Index].Data = nil then
    Exit;
  // the list draws row and selection; each value shows as a small sample in
  // its own colors over the text of windows, bold when the value is drawn
  // bold in the editor
  with lvItems.Canvas, PHighLightRec(lvItems.Items[Index].Data)^ do
  begin
    f := Cardinal(Fore);
    b := Cardinal(Back);
    Font.Assign(lvItems.Font);
    if Bold then
      Font.Style := [fsBold]
    else
      Font.Style := [];
    if f <> Cardinal(clNone) then
      Font.Color := f
    else
      Font.Color := THTheme.Text;
    if b <> Cardinal(clNone) then
      Brush.Color := b
    else
      Brush.Color := THTheme.Surface;
    s := lvItems.Items[Index].Caption;
    R := Classes.Rect(Rect.Left, Rect.Top + 3, Rect.Left + TextWidth(s) + 14, Rect.Bottom - 3);
    Pen.Color := Brush.Color;
    RoundRect(R.Left, R.Top, R.Right, R.Bottom, 6, 6);
    Brush.Style := bsClear;
    TextOut(R.Left + 7, (Rect.Top + Rect.Bottom - TextHeight(s)) div 2, s);
    Brush.Style := bsSolid;
  end;
end;

procedure THighlightSettings.lvItemsSelectItem(Sender: TObject;
  Item: ComCtrls.TListItem; Selected: Boolean);
begin
  lvItemsClick(Sender);
end;

procedure THighlightSettings.lvItemsClick(Sender: TObject);
begin
  SetControls;
end;

procedure THighlightSettings.SetControls;
var
  sIn, sOut: string;
  i: Int64;
begin
  FCanChange := False;
  try
    with lvItems do
    begin
      btnUp.Enabled := ItemIndex > 0;
      btnDown.Enabled := (ItemIndex <> -1) and (ItemIndex < Pred(Items.Count));
      btnDelete.Enabled := ItemIndex > -1;
      btnClear.Enabled := Items.Count > 0;
      btnNew.Enabled := Items.Count < 32;
      edHex.Enabled := ItemIndex > -1;
      cbFore.Enabled := edHex.Enabled;
      cbBack.Enabled := edHex.Enabled;
      lbHeadKind.Enabled := edHex.Enabled;
      rbSequence.Enabled := edHex.Enabled;
      rbAny.Enabled := edHex.Enabled;
      btnSave.Enabled := Items.Count > 0;
      if edHex.Enabled then
      begin
        sIn := Items[ItemIndex].Caption;
        SetLength(sOut, Length(sIn));
        ConvertHexToBin(PChar(sIn), PChar(sOut), Length(sIn),
          False, i);
        edHex.DataSize := 0;
        edHex.AppendBuffer(PChar(sOut), i);
        edHex.SeekToEOF;
        with PHighLightRec(lvItems.Items[lvItems.ItemIndex].Data)^ do
        begin
          cbFore.Selected := Fore;
          cbBack.Selected := Back;
          case Kind of
            hpkAny: rbAny.Checked := True;
          else
            rbSequence.Checked := True;
          end;
          case Pane of
            hpHex: rbHexPane.Checked := True;
            hpChars: rbCharPane.Checked := True;
          else
            rbBothPanes.Checked := True;
          end;
          cbBold.Checked := Bold;
        end;
        SetHexerColors;
      end
      else
        edHex.DataSize := 0;
    end;
  finally
    FCanChange := True;
  end;
end;

procedure THighlightSettings.btnUpClick(Sender: TObject);
var
  i: Integer;
begin
  i := lvItems.ItemIndex;
  lvItems.Items.Exchange(i, i - 1);
  lvItems.ItemIndex := i - 1;
  SetControls;
end;

procedure THighlightSettings.btnDownClick(Sender: TObject);
var
  i: Integer;
begin
  i := lvItems.ItemIndex;
  lvItems.Items.Exchange(i, i + 1);
  lvItems.ItemIndex := i + 1;
  SetControls;
end;

procedure THighlightSettings.btnDeleteClick(Sender: TObject);
begin
  DeleteListItem(lvItems.ItemIndex);
  if lvItems.Items.Count > 0 then
    lvItems.ItemIndex := 0;
  SetControls;
end;

procedure THighlightSettings.btnClearClick(Sender: TObject);
var
  i: integer;
begin
  if Bool(lvItems.Items.Count) then
    for i := Pred(lvItems.Items.Count) downto 0
    do
      DeleteListItem(i);
  SetControls;
end;

procedure THighlightSettings.btnNewClick(Sender: TObject);
begin
  lvItems.ItemIndex := AddListItem('');
  SetControls;
end;

procedure THighlightSettings.cbForeSelect(Sender: TObject);
begin
  if FCanChange and (lvItems.ItemIndex > -1) then
    with PHighLightRec(lvItems.Items[lvItems.ItemIndex].Data)^ do
    begin
      Fore := Cardinal(cbFore.Selected);
      SetHexerColors;
    end;
end;

procedure THighlightSettings.cbBackSelect(Sender: TObject);
begin
  if FCanChange and (lvItems.ItemIndex > -1) then
    with PHighLightRec(lvItems.Items[lvItems.ItemIndex].Data)^ do
    begin
      Back := Cardinal(cbBack.Selected);
      SetHexerColors;
    end;
end;

{ the colours of the item in the preview; no colour (clNone) is that of the
  editor, which keeps its own colour then }
procedure THighlightSettings.SetHexerColors;
var
  Fore, Back: TColor;
begin
  Fore := cbFore.Selected;
  if Fore = clNone then
    Fore := EditorFore;
  Back := cbBack.Selected;
  if Back = clNone then
    Back := EditorBack;
  edHex.Font.Color := Fore;
  edHex.Colors.ChangedText := Fore;
  edHex.Colors.EvenColumn := Fore;
  edHex.Colors.OddColumn := Fore;
  edHex.Colors.Background := Back;
  edHex.Colors.ChangedBackground := Back;
  edHex.Colors.ActiveFieldBackground := Back;
  if cbBold.Checked then
    edHex.Font.Style := [fsBold]
  else
    edHex.Font.Style := [];
end;

procedure THighlightSettings.edHexChange(Sender: TObject);
var
  s: string;
  i: integer;
begin
  if FCanChange and (lvItems.ItemIndex > -1) then
    with edHex do
    begin
      s := '';
      if DataSize > 0 then
        for i := 0 to Pred(DataSize) do
          s := s+IntToHex(Data[i],2)+' ';
      lvItems.Items[lvItems.ItemIndex].Caption := s;
    end;
end;

procedure THighlightSettings.rbKindClick(Sender: TObject);
begin
  // also comes for the one that gets unchecked
  if FCanChange and (lvItems.ItemIndex > -1) and TRadioButton(Sender).Checked then
    with PHighLightRec(lvItems.Items[lvItems.ItemIndex].Data)^ do
      if Sender = rbAny then
        Kind := hpkAny
      else
        Kind := hpkSequence;
end;

procedure THighlightSettings.rbPaneClick(Sender: TObject);
begin
  if FCanChange and (lvItems.ItemIndex > -1) and TRadioButton(Sender).Checked then
    with PHighLightRec(lvItems.Items[lvItems.ItemIndex].Data)^ do
      if Sender = rbHexPane then
        Pane := hpHex
      else if Sender = rbCharPane then
        Pane := hpChars
      else
        Pane := hpBoth;
end;

procedure THighlightSettings.cbBoldClick(Sender: TObject);
begin
  if FCanChange and (lvItems.ItemIndex > -1) then
    with PHighLightRec(lvItems.Items[lvItems.ItemIndex].Data)^ do
    begin
      Bold := cbBold.Checked;
      SetHexerColors;
    end;
end;

procedure THighlightSettings.btnSaveClick(Sender: TObject);
var
  FileName: string;
  H: THighlights;
begin
  if not ValueHighlights.Host.AskSaveName(STR_SAVE_TITLE, STR_FILTER, 'hlt', FileName) then
    Exit;
  GetHighLights(H);
  SaveHighlights(H, FileName);
end;

procedure THighlightSettings.btnOpenClick(Sender: TObject);
var
  FileName: string;
begin
  if ValueHighlights.Host.AskOpenName(STR_OPEN_TITLE, STR_FILTER, FileName) then
    SetHighLights(LoadHighlights(FileName));
end;

function THighlightSettings.AddListItem(const s: string): integer;
var
  p: PHighLightRec;
begin
  p := GetMem(sizeof(THighLightRec));
  p^.Fore := Cardinal(clWindowText);
  p^.Back := Cardinal(clWindow);
  p^.Kind := hpkSequence;
  p^.Pane := hpBoth;
  p^.Bold := False;
  with lvItems.Items.Add do
  begin
    Caption := s;
    Data := p;
    Result := Index;
  end;
end;

procedure THighlightSettings.DeleteListItem(const Index: integer);
begin
  FreeMem(PHighLightRec(lvItems.Items[Index].Data));
  lvItems.Items.Delete(Index);
end;

destructor THighlightSettings.Destroy;
var
  i: Integer;
begin
  for i := lvItems.Items.Count - 1 downto 0 do
    DeleteListItem(i);
  inherited Destroy;
end;

initialization
  RegisterSettingsPage(THighlightSettings);

end.
