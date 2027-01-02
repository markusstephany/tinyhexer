(*
  Tiny Hexer - command palette
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a field with a list below, without a frame. the focus stays in the field, its
  name for screen readers tells the entry chosen in the list. what is in the
  list and in which order: uPalette
*)
unit fdlgPalette;

{$MODE DELPHI}

interface

uses
  LCLType, Classes, Types, Messages, Controls, StdCtrls, THFields, THPopup, THAccessible, uMTHForm, uPalette;

type
  TPaletteAnswer = (paNothing, paRun, paShortcut);

  TPaletteEdit = class(TTHEdit)
  private
    FOnDescribe: TTHAccDescribeEvent;
  protected
    procedure CreateWnd; override;
  end;

  TdlgPalette = class(TMTHForm)
    edSearch: TPaletteEdit;
    lbItems: TTHListBox;
    lbHint: TLabel;
  private
    FItems: TPaletteItems;
    FRecent: TStrings;
    FRows: TIntegerDynArray;
    FRecentRows: Integer;
    FAnswer: TPaletteAnswer;
    procedure SearchChange(Sender: TObject);
    procedure SearchKeyPress(Sender: TObject; var Key: Char);
    procedure PaletteKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PalettePaint(Sender: TObject);
    procedure ItemsDraw(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure ItemsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure SearchDescribe(Part: Integer; var Info: TTHAccInfo);
    procedure Choose(Row: Integer);
    procedure Answer(Value: TPaletteAnswer);
    procedure UMClickBeside(var Message: TMessage); message UM_CLICKBESIDE;
  public
    constructor CreatePalette(const AItems: TPaletteItems; ARecent: TStrings);
    // the entry chosen, -1 without
    function Current: Integer;
    // at the top of Place (on the screen); Index: of the items
    function Execute(const Place: TRect; out Index: Integer): TPaletteAnswer;
  end;

implementation

uses
  SysUtils, Math, Forms, Graphics, THGdi, THShortcutEdit, THThemeCore;

resourcestring
  STR_PALETTE = 'Command palette';
  STR_SEARCH = 'Command';
  STR_HINT_RUN = 'Enter runs it';
  STR_HINT_PAGE = 'Enter opens it';
  STR_HINT_FILE = 'Enter goes to it';
  STR_HINT_SHORTCUT = ', Ctrl+Enter changes its shortcut';
  STR_HINT_NOTNOW = 'Not available now';
  STR_HINT_NOTHING = 'Nothing found';

const
  PALETTE_WIDTH = 480;
  PALETTE_ROWS = 12;
  ROW_HEIGHT = 28;
  MARGIN = 8;
  EDIT_HEIGHT = 23;
  HINT_HEIGHT = 18;
  TEXT_LEFT = 28;

function Sc(N: Integer): Integer;
begin
  Result := MulDiv(N, Screen.PixelsPerInch, 96);
end;

{ TPaletteEdit }

procedure TPaletteEdit.CreateWnd;
begin
  inherited CreateWnd;
  if Assigned(FOnDescribe) then
    MakeAccessible(Self, FOnDescribe);
end;

{ TdlgPalette }

constructor TdlgPalette.CreatePalette(const AItems: TPaletteItems; ARecent: TStrings);
begin
  inherited CreateNew(nil, 0);
  FItems := AItems;
  FRecent := ARecent;
  Caption := STR_PALETTE;
  HelpType := htKeyword;
  HelpKeyword := 'tdlgpalette';
  Font.Name := 'Segoe UI';
  Font.Height := -Sc(12);
  Font.Color := clWindowText;
  Color := clBtnFace;
  BorderStyle := bsNone;
  Position := poDesigned;
  KeyPreview := True;
  OnKeyDown := PaletteKeyDown;
  OnPaint := PalettePaint;
  ClientWidth := Sc(PALETTE_WIDTH);
  ClientHeight := Sc(4 * MARGIN + EDIT_HEIGHT + PALETTE_ROWS * ROW_HEIGHT + HINT_HEIGHT);

  edSearch := TPaletteEdit.Create(Self);
  edSearch.FOnDescribe := SearchDescribe;
  edSearch.Parent := Self;
  edSearch.AutoSize := False;
  edSearch.SetBounds(Sc(MARGIN), Sc(MARGIN), ClientWidth - 2 * Sc(MARGIN), Sc(EDIT_HEIGHT));
  edSearch.OnChange := SearchChange;
  edSearch.OnKeyPress := SearchKeyPress;

  lbItems := TTHListBox.Create(Self);
  lbItems.Parent := Self;
  lbItems.BorderStyle := bsNone;
  lbItems.Style := lbOwnerDrawFixed;
  lbItems.ItemHeight := Sc(ROW_HEIGHT);
  lbItems.IntegralHeight := False;
  lbItems.TabStop := False;
  lbItems.Color := clBtnFace;
  lbItems.SetBounds(Sc(MARGIN), Sc(2 * MARGIN + EDIT_HEIGHT), ClientWidth - 2 * Sc(MARGIN),
    PALETTE_ROWS * lbItems.ItemHeight);
  lbItems.OnDrawItem := ItemsDraw;
  lbItems.OnMouseUp := ItemsMouseUp;

  lbHint := TLabel.Create(Self);
  lbHint.Parent := Self;
  lbHint.AutoSize := False;
  lbHint.SetBounds(Sc(MARGIN + 4), lbItems.Top + lbItems.Height + Sc(MARGIN),
    ClientWidth - 2 * Sc(MARGIN + 4), Sc(HINT_HEIGHT));
  SearchChange(nil);
end;

procedure TdlgPalette.SearchChange(Sender: TObject);
var
  i: Integer;
  S: string;
begin
  FRows := PaletteRows(FItems, edSearch.Text, FRecent, FRecentRows);
  lbItems.Items.BeginUpdate;
  try
    lbItems.Items.Clear;
    for i in FRows do
    begin
      // for screen readers, the row is drawn from the entry
      S := FItems[i].Name;
      if FItems[i].Path <> '' then
        S := S + ', ' + FItems[i].Path;
      if HotKeyText(FItems[i].ShortCut) <> '' then
        S := S + ', ' + HotKeyText(FItems[i].ShortCut);
      lbItems.Items.Add(S);
    end;
  finally
    lbItems.Items.EndUpdate;
  end;
  Choose(0);
end;

procedure TdlgPalette.Choose(Row: Integer);
var
  S: string;
begin
  Row := EnsureRange(Row, -1, High(FRows));
  lbItems.ItemIndex := Row;
  if Row < 0 then
    S := STR_HINT_NOTHING
  else
    with FItems[FRows[Row]] do
      if not Enabled then
        S := STR_HINT_NOTNOW
      else
        case Kind of
          pkFile: S := STR_HINT_FILE;
          pkPage: S := STR_HINT_PAGE;
        else
          S := STR_HINT_RUN;
        end;
  if (Row >= 0) and FItems[FRows[Row]].CanChange then
    S := S + STR_HINT_SHORTCUT;
  lbHint.Caption := S;
  AccChanged(edSearch, EVENT_OBJECT_NAMECHANGE);
end;

function TdlgPalette.Current: Integer;
begin
  Result := lbItems.ItemIndex;
  if (Result >= 0) and (Result <= High(FRows)) then
    Result := FRows[Result]
  else
    Result := -1;
end;

procedure TdlgPalette.SearchDescribe(Part: Integer; var Info: TTHAccInfo);
begin
  Info.Role := ROLE_SYSTEM_TEXT;
  if lbItems.ItemIndex >= 0 then
    Info.Name := UnicodeString(STR_SEARCH + ': ' + lbItems.Items[lbItems.ItemIndex])
  else
    Info.Name := UnicodeString(STR_SEARCH + ': ' + STR_HINT_NOTHING);
end;

procedure TdlgPalette.Answer(Value: TPaletteAnswer);
var
  i: Integer;
begin
  i := Current;
  if i < 0 then
    Exit;
  case Value of
    paRun:
      if not FItems[i].Enabled then
        Exit;
    paShortcut:
      if not FItems[i].CanChange then
        Exit;
  end;
  FAnswer := Value;
  ModalResult := mrOK;
end;

procedure TdlgPalette.PaletteKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift = [] then
    case Key of
      VK_UP: Choose(Max(0, lbItems.ItemIndex - 1));
      VK_DOWN: Choose(lbItems.ItemIndex + 1);
      VK_PRIOR: Choose(Max(0, lbItems.ItemIndex - PALETTE_ROWS + 1));
      VK_NEXT: Choose(lbItems.ItemIndex + PALETTE_ROWS - 1);
      VK_RETURN: Answer(paRun);
      VK_ESCAPE: ModalResult := mrCancel;
    else
      Exit;
    end
  else if (Shift = [ssCtrl]) and (Key = VK_RETURN) then
    Answer(paShortcut)
  else
    Exit;
  Key := 0;
end;

// no beep of windows
procedure TdlgPalette.SearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key in [#10, #13, #27] then
    Key := #0;
end;

procedure TdlgPalette.ItemsMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Row: Integer;
begin
  Row := lbItems.GetIndexAtXY(X, Y);
  if (Button = mbLeft) and (Row >= 0) then
  begin
    Choose(Row);
    Answer(paRun);
  end;
  if (ModalResult = mrNone) and edSearch.CanFocus then
    edSearch.SetFocus;
end;

procedure TdlgPalette.UMClickBeside(var Message: TMessage);
begin
  if ModalResult = mrNone then
    ModalResult := mrCancel;
end;

procedure TdlgPalette.PalettePaint(Sender: TObject);
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := THTheme.BtnBorder;
  Canvas.Rectangle(ClientRect);
end;

procedure TdlgPalette.ItemsDraw(Control: TWinControl; Index: Integer; ARect: TRect;
  State: TOwnerDrawState);
var
  C: TCanvas;
  R: TRect;
  X, Limit: Integer;
  S: string;
  TS: TTextStyle;

  procedure Text(const AText: string; Color: TColor);
  begin
    C.Font.Color := Color;
    if X < Limit then
      C.TextRect(Types.Rect(X, ARect.Top, Limit, ARect.Bottom), X, ARect.Top, AText, TS);
    Inc(X, C.TextWidth(AText));
  end;

begin
  if (Index < 0) or (Index > High(FRows)) then
    Exit;
  C := lbItems.Canvas;
  C.Font.Assign(Font);
  C.Brush.Style := bsSolid;
  C.Brush.Color := THTheme.Window;
  C.FillRect(ARect);
  R := ARect;
  Inc(R.Top);
  Dec(R.Bottom);
  Dec(R.Right, Sc(4));
  if odSelected in State then
  begin
    C.Brush.Color := THTheme.BtnDown;
    C.Pen.Color := THTheme.BtnDown;
    C.RoundRect(R, 8, 8);
    C.Brush.Color := THTheme.AccFill;
    C.Pen.Color := THTheme.AccFill;
    C.RoundRect(R.Left, R.Top + Sc(6), R.Left + Sc(3), R.Bottom - Sc(6), 3, 3);
  end;
  // below those used last
  if (Index = FRecentRows - 1) and (Index < High(FRows)) then
  begin
    C.Pen.Color := THTheme.Line;
    C.Line(R.Left, ARect.Bottom - 1, R.Right, ARect.Bottom - 1);
  end;
  C.Brush.Style := bsClear;
  TS := Default(TTextStyle);
  TS.Layout := tlCenter;
  TS.SingleLine := True;
  TS.EndEllipsis := True;
  TS.Clipping := True;
  with FItems[FRows[Index]] do
  begin
    if Checked then
      DrawSymbol(C.Handle, Types.Rect(R.Left + Sc(6), R.Top, R.Left + Sc(TEXT_LEFT - 2), R.Bottom),
        GLYPH_CHECK, ColorToRGB(IfThen(Enabled, THTheme.Text, THTheme.TextDisabled)), -Sc(12), False);
    Limit := R.Right - Sc(8);
    S := HotKeyText(ShortCut);
    if S <> '' then
    begin
      X := Limit - C.TextWidth(S);
      Text(S, IfThen(Enabled, THTheme.TextSecondary, THTheme.TextDisabled));
      Limit := Limit - C.TextWidth(S) - Sc(12);
    end;
    X := R.Left + Sc(TEXT_LEFT);
    Text(Name, IfThen(Enabled, THTheme.Text, THTheme.TextDisabled));
    Inc(X, Sc(10));
    Text(Path, IfThen(Enabled, THTheme.TextSecondary, THTheme.TextDisabled));
  end;
  C.Brush.Style := bsSolid;
end;

function TdlgPalette.Execute(const Place: TRect; out Index: Integer): TPaletteAnswer;
var
  WA: TRect;
begin
  WA := Screen.MonitorFromPoint(CenterPoint(Place)).WorkareaRect;
  Left := EnsureRange((Place.Left + Place.Right - Width) div 2, WA.Left, Max(WA.Left, WA.Right - Width));
  Top := EnsureRange(Place.Top, WA.Top, Max(WA.Top, WA.Bottom - Height));
  FAnswer := paNothing;
  Index := -1;
  if ShowPopup(Self) = mrOK then
  begin
    Result := FAnswer;
    Index := Current;
  end
  else
    Result := paNothing;
end;

end.
