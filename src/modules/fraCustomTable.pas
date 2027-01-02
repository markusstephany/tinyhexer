(*
  Tiny Hexer - settings page: the user defined character table
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraCustomTable;

{$mode delphi}

interface

uses
  THButtons, THFields, uSettingsPages, SysUtils, Windows, Classes, Controls,
  Forms, THHexEditor, THCharTables, THCharsets, Menus, StdCtrls, ExtCtrls;

type
  TCustomTableSettings = class(TSettingsPage)
    pnTable: TPanel;
    btnLoad: TTHButton;
    btnSave: TTHButton;
    btnReset: TTHButton;
    btnCopy: TTHButton;
    lbPos: TLabel;
    lbTwice: TLabel;
    PopupMenu1: TPopupMenu;
    Macintoshtable1: TMenuItem;
    EBCDICCP38table1: TMenuItem;
    OEMcharsettable1: TMenuItem;
    procedure btnLoadClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure Macintoshtable1Click(Sender: TObject);
    procedure EBCDICCP38table1Click(Sender: TObject);
    procedure OEMcharsettable1Click(Sender: TObject);
    procedure edTableChange(Sender: TObject);
    procedure edTableSelectionChanged(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
  private
    procedure ShowTable(const Table: TTHCharTable);
    // what the editor shows
    function GetTable: TTHCharTable;
    procedure MarkChanges;
  public
    edTable: TTHHexEditor;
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
  uCustomTable;

{$R *.lfm}

{ the editor has the colours of the design (the marks of the bytes that are
  not 1:1 are data and stay) }
procedure TCustomTableSettings.ThemeChanged;
begin
  if edTable = nil then
    Exit;
  edTable.UseThemeColors;
  edTable.Invalidate;
end;

resourcestring
  STR_TITLE = 'Character table';
  STR_OPEN_TRANS_TITLE = 'Open translation table';
  STR_SAVE_TRANS_TITLE = 'Save translation table';
  STR_OPENSAVE_TRANS_FILTER = 'Character table (*.tbl)|*.tbl';
  STR_CT_POS = 'Byte %.2x: U+%.4x';
  STR_CT_TWICE = 'Bytes %.2x and %.2x have the same character. Typing, searching and converting use %0:.2x.';
  STR_CT_ERR_HALF = 'Byte %.2x: a character beyond U+FFFF cannot be used in the table.';

const
  STR_OPENSAVE_TRANS_EXT = 'tbl';

class function TCustomTableSettings.PageName: string;
begin
  Result := 'chartable';
end;

class function TCustomTableSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TCustomTableSettings.Group: TSettingsGroup;
begin
  Result := sgEditor;
end;

class function TCustomTableSettings.Place: Integer;
begin
  Result := 50;
end;

class function TCustomTableSettings.Help: string;
begin
  Result := 'TdlgCustomTranslation';
end;

class function TCustomTableSettings.Available: Boolean;
begin
  Result := CustomTable <> nil;
end;

procedure TCustomTableSettings.Fill;
begin
  // not in the form: it needs a window while it is read
  edTable := TTHHexEditor.Create(Self);
  edTable.Parent := pnTable;
  edTable.Align := alClient;
  edTable.TabStop := True;
  edTable.BorderStyle := bsSingle;
  edTable.Font.Name := 'Consolas';
  edTable.Font.Height := pnTable.Scale96ToFont(-13);
  // two bytes for each character
  edTable.Charset := csUtf16BE;
  edTable.BytesPerRow := 16;
  edTable.BytesPerColumn := 2;
  edTable.OffsetFormat := '2%2!10:|';
  edTable.FocusFrame := True;
  edTable.AllowInsertMode := False;
  edTable.DrawGridLines := False;
  edTable.DrawGutter3D := False;
  edTable.ShowRuler := True;
  edTable.MaxUndo := 1;
  ThemeChanged;
  ShowTable(THCustomChars);
  edTable.NoSizeChange := True;
  edTable.OnChange := edTableChange;
  edTable.OnSelectionChanged := edTableSelectionChanged;
end;

procedure TCustomTableSettings.Apply;
begin
  CustomTable.TakeTable(GetTable);
end;

procedure TCustomTableSettings.ShowTable(const Table: TTHCharTable);
var
  T: TTHCharTable;
  b: Byte;
begin
  for b := 0 to 255 do
    T[b] := NtoBE(Table[b]);
  edTable.DataSize := SizeOf(T);
  edTable.WriteBuffer(T, 0, SizeOf(T));
  MarkChanges;
  edTableSelectionChanged(edTable); // the position was empty
end;

function TCustomTableSettings.GetTable: TTHCharTable;
var
  b: Byte;
begin
  edTable.ReadBuffer(Result, 0, SizeOf(Result));
  for b := 0 to 255 do
  begin
    Result[b] := BEtoN(Result[b]);
    if (Result[b] >= $D800) and (Result[b] <= $DFFF) then
      raise Exception.CreateFmt(STR_CT_ERR_HALF, [b]);
  end;
end;

// marks what differs from the ansi code page, and names a character that is there twice
procedure TCustomTableSettings.MarkChanges;
var
  T, Ansi: TTHCharTable;
  b, First: Byte;
begin
  Ansi := AnsiCharTable;
  edTable.ReadBuffer(T, 0, SizeOf(T));
  lbTwice.Caption := '';
  for b := 0 to 255 do
    T[b] := BEtoN(T[b]);
  for b := 0 to 255 do
  begin
    edTable.ByteChanged[b * 2] := T[b] <> Ansi[b];
    edTable.ByteChanged[b * 2 + 1] := T[b] <> Ansi[b];
    if (lbTwice.Caption = '') and FindCharByte(T, WideChar(T[b]), First) and (First <> b) then
      lbTwice.Caption := Format(STR_CT_TWICE, [First, b]);
  end;
  edTable.Repaint;
end;

procedure TCustomTableSettings.btnLoadClick(Sender: TObject);
var
  aName: string;
begin
  if CustomTable.Host.AskOpenName(STR_OPEN_TRANS_TITLE, STR_OPENSAVE_TRANS_FILTER, aName) then
    ShowTable(LoadCharTable(aName));
end;

procedure TCustomTableSettings.btnSaveClick(Sender: TObject);
var
  aName: string;
  T: TTHCharTable;
begin
  T := GetTable;
  if CustomTable.Host.AskSaveName(STR_SAVE_TRANS_TITLE, STR_OPENSAVE_TRANS_FILTER,
    STR_OPENSAVE_TRANS_EXT, aName) then
    SaveCharTable(T, aName);
end;

procedure TCustomTableSettings.btnResetClick(Sender: TObject);
begin
  ShowTable(AnsiCharTable);
end;

procedure TCustomTableSettings.Macintoshtable1Click(Sender: TObject);
begin
  ShowTable(TH_CHARS_MAC);
end;

procedure TCustomTableSettings.EBCDICCP38table1Click(Sender: TObject);
begin
  ShowTable(TH_CHARS_EBCDIC);
end;

procedure TCustomTableSettings.OEMcharsettable1Click(Sender: TObject);
begin
  ShowTable(OemCharTable);
end;

// all are marked again (undo or paste change more than one)
procedure TCustomTableSettings.edTableChange(Sender: TObject);
begin
  if edTable.DataSize = SizeOf(TTHCharTable) then
  begin
    MarkChanges;
    edTableSelectionChanged(edTable);
  end;
end;

procedure TCustomTableSettings.edTableSelectionChanged(
  Sender: TObject);
var
  Place: Integer;
begin
  Place := edTable.GetCursorPos div 2;
  lbPos.Caption := Format(STR_CT_POS, [Place,
    edTable.Data[Place * 2] shl 8 or edTable.Data[Place * 2 + 1]]);
end;

procedure TCustomTableSettings.btnCopyClick(Sender: TObject);
var
  P: TPoint;
begin
  P := btnCopy.ClientToScreen(Point(0, btnCopy.Height));
  PopupMenu1.PopUp(P.X, P.Y);
end;

initialization
  RegisterSettingsPage(TCustomTableSettings);

end.
