(*
  Tiny Hexer - settings pages: how an editor looks
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  both pages show the same example and edit the same values (TEditorLook):
  those of the current file, without one those of new files
*)
unit fraEditorLook;

{$MODE DELPHI}

interface

uses
  Classes, Controls, Graphics, StdCtrls, ExtCtrls, THHexEditor, THHexEditorEx,
  uDataConv, uSettingsPages;

type
  TEditorLook = record
    Props: string;         // of the editor, with the colors of the design
    OffsetFormat: TNumberFormat;
    HasFile: Boolean;      // False: for new files
    FixedSize: Boolean;
    CanFixSize: Boolean;   // not for disks and memory
    CanApplyToAll: Boolean;
    HexLowerCase: Boolean; // from the settings of the program
    ApplyToAll: Boolean;
    AsDefault: Boolean;
    // after OK
    Changed: Boolean;
    Result: string;
    SizeChanged: Boolean;
    First: string;         // to see a change
  end;

  TEditorLookPage = class(TSettingsPage)
    pnPreview: TPanel;
    lbPreview: TLabel;
    lbApplyTo: TLabel;
    cbAll: TCheckBox;
    cbDefault: TCheckBox;
    lbApplyNote: TLabel;
    procedure HexerGetOffsetText(Sender: TObject; const Number: Int64;
      var OffsetText: string);
    procedure HexerGetColor(Sender: TCustomTHHexEditor; var Fore,
      Back: TColor; var Bold: Boolean);
  private
    procedure PublicForEditors(Sender: TObject; const PropertyIndex: integer;
      var IsPublic: Boolean);
    procedure PublicForPages(Sender: TObject; const PropertyIndex: integer;
      var IsPublic: Boolean);
  public
    Hexer: TTHHexEditorEx;
    class var Look: ^TEditorLook; // while the dialog is open
    class function Group: TSettingsGroup; override;
    class function Help: string; override;
    procedure Fill; override;
    procedure Enter; override;
    procedure Leave; override;
    procedure Apply; override;
  end;

// Props: of an editor or the default ones
procedure StartEditorLook(out Look: TEditorLook; const Props: string);

implementation

uses
  SysUtils, uUtils, uEditorDefaults;

{$R *.lfm}

resourcestring
  STR_ONLY_THIS = 'If unchecked, only the current file changes.';
  STR_ONLY_NEW = 'No file is open: this is for new files.';

procedure StartEditorLook(out Look: TEditorLook; const Props: string);
var
  sl: TStringList;
  i: Integer;
begin
  Look := Default(TEditorLook);
  Look.CanFixSize := True;
  Look.OffsetFormat := nfHex;
  sl := TStringList.Create;
  try
    sl.Text := Props;
    i := sl.IndexOfName('OffsetIndex');
    if i >= 0 then
    begin
      i := StrToIntDef(sl.Values['OffsetIndex'], Integer(nfHex));
      if TNumberFormat(i) in [nfDec, nfOct, nfHex, nfNone] then
        Look.OffsetFormat := TNumberFormat(i);
      sl.Delete(sl.IndexOfName('OffsetIndex'));
    end;
    if not TryStrToBool(sl.Values['#' + IntToStr(THPROP_NoSizeChange)], Look.FixedSize) then
      Look.FixedSize := False;
    Look.Props := sl.Text;
  finally
    sl.Free;
  end;
end;

{ TEditorLookPage }

class function TEditorLookPage.Group: TSettingsGroup;
begin
  Result := sgView;
end;

class function TEditorLookPage.Help: string;
begin
  Result := 'TdlgEditorOptions';
end;

// some bytes in the colors that an editor only shows at times. the editor
// measures its font, for that it needs the window: not in the form
procedure TEditorLookPage.Fill;
var
  i: Integer;
  S: string;
  Mark: TTHBookMark;
begin
  Hexer := TTHHexEditorEx.Create(Self);
  Hexer.Parent := pnPreview;
  Hexer.SetBounds(lbPreview.Left, pnPreview.Scale96ToFont(28),
    pnPreview.ClientWidth - 2 * lbPreview.Left, pnPreview.Scale96ToFont(160));
  Hexer.Anchors := [akTop, akLeft, akRight];
  Hexer.TabOrder := 0;
  SetEditorDefaults(Hexer);
  // inserting shows no changed bytes; the pages do not keep this
  Hexer.InsertMode := False;
  Hexer.WantTabs := False;
  Hexer.OnGetColor := HexerGetColor;
  Hexer.OnGetOffsetText := HexerGetOffsetText;
  S := '';
  for i := 0 to 255 do
    S := S + Char(i);
  Hexer.AsText := S;
  Hexer.Seek(0, soFromBeginning);
  Mark.mPosition := 2;
  Mark.mInCharField := True;
  Hexer.Bookmark[4] := Mark;
  Hexer.ByteChanged[2] := True;
  Hexer.ByteChanged[3] := True;
  cbDefault.Enabled := Look^.HasFile;
  cbAll.Enabled := Look^.CanApplyToAll;
  if Look^.HasFile then
    lbApplyNote.Caption := STR_ONLY_THIS
  else
    lbApplyNote.Caption := STR_ONLY_NEW;
end;

procedure TEditorLookPage.Enter;
begin
  Hexer.OnQueryPublicProperty := PublicForPages;
  Hexer.PropertiesAsString := Look^.Props;
  Hexer.HexLowerCase := Look^.HexLowerCase;
  if Look^.First = '' then
    Look^.First := Hexer.PropertiesAsString;
  cbDefault.Checked := Look^.AsDefault or not Look^.HasFile;
  cbAll.Checked := Look^.ApplyToAll;
end;

procedure TEditorLookPage.Leave;
begin
  Look^.Props := Hexer.PropertiesAsString;
  Look^.AsDefault := cbDefault.Checked;
  Look^.ApplyToAll := cbAll.Checked;
end;

// both pages: the same result
procedure TEditorLookPage.Apply;
var
  sl: TStringList;
begin
  Enter;
  Look^.Changed := Look^.ApplyToAll or (Look^.HasFile and Look^.AsDefault) or Look^.SizeChanged or (Look^.Props <> Look^.First);
  Hexer.OnQueryPublicProperty := PublicForEditors;
  sl := TStringList.Create;
  try
    sl.Text := Hexer.PropertiesAsString;
    if Look^.CanFixSize then
      sl.Values['#' + IntToStr(THPROP_NoSizeChange)] := BoolToStr(Look^.FixedSize, True);
    Look^.Result := sl.Text;
  finally
    sl.Free;
  end;
end;

// what the pages do not show stays with the example
procedure TEditorLookPage.PublicForPages(Sender: TObject;
  const PropertyIndex: integer; var IsPublic: Boolean);
begin
  IsPublic := not MatchIntegers(PropertyIndex, NO_PROPS1, [THPROP_ReadOnlyView], []);
end;

procedure TEditorLookPage.PublicForEditors(Sender: TObject;
  const PropertyIndex: integer; var IsPublic: Boolean);
begin
  IsPublic := not MatchIntegers(PropertyIndex, NO_PROPS1, NO_PROPS2,
    [THPROP_ReadOnlyView, THPROP_CharsetId]);
end;

procedure TEditorLookPage.HexerGetOffsetText(Sender: TObject;
  const Number: Int64; var OffsetText: string);
begin
  OffsetText := Offset2String(Look^.OffsetFormat, Number);
end;

procedure TEditorLookPage.HexerGetColor(Sender: TCustomTHHexEditor;
  var Fore, Back: TColor; var Bold: Boolean);
begin
  with Sender do
    case DrawDataPosition of
      22,23:
      begin
        Back := Hexer.Colors.ValueEditBack;
        Fore := Hexer.Colors.ValueEditFore;
      end;
      32,33:
      begin
        Back := Hexer.Colors.CompareBack;
        Fore := Hexer.Colors.CompareFore;
      end;
    end;
end;

end.
