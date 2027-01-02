(*
  Tiny Hexer - tests of the command palette
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the search and the order (uPalette), the window without showing it
*)
unit tcPalette;

{$mode delphi}

interface

uses
  Classes, fpcunit, testregistry, uPalette;

type
  TTestPalette = class(TTestCase)
  private
    FItems: TPaletteItems;
    FRecent: TStringList;
    procedure Add(const Name, Path, Command: string; Kind: TPaletteKind = pkCommand;
      Enabled: Boolean = True);
    // the names, a | below those used last
    function Rows(const Search: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure WordsInAnyOrder;
    procedure WhereItSearches;
    procedure BeginningOfWordsFirst;
    procedure FilesBelowGreyLast;
    procedure RecentFirst;
    procedure RecentShowsTen;
    procedure RecentKeepsTwenty;
  end;

  TTestPaletteWindow = class(TTestCase)
  published
    procedure Keys;
    procedure GreyStaysOpen;
    procedure Hint;
    procedure NothingFound;
  end;

implementation

uses
  SysUtils, Forms, Controls, StdCtrls, LCLType, fdlgPalette;

{ TTestPalette }

procedure TTestPalette.SetUp;
begin
  FItems := nil;
  FRecent := TStringList.Create;
end;

procedure TTestPalette.TearDown;
begin
  FreeAndNil(FRecent);
end;

procedure TTestPalette.Add(const Name, Path, Command: string; Kind: TPaletteKind;
  Enabled: Boolean);
var
  Item: TPaletteItem;
begin
  Item := Default(TPaletteItem);
  Item.Kind := Kind;
  Item.Name := Name;
  Item.Path := Path;
  Item.Command := Command;
  Item.Key := Command;
  Item.Enabled := Enabled;
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := Item;
end;

function TTestPalette.Rows(const Search: string): string;
var
  i, n, Recent: Integer;
begin
  Result := '';
  n := 0;
  for i in PaletteRows(FItems, Search, FRecent, Recent) do
  begin
    Result := Result + FItems[i].Name + ';';
    Inc(n);
    if n = Recent then
      Result := Result + '|';
  end;
end;

procedure TTestPalette.WordsInAnyOrder;
begin
  Add('Save copy as...', 'File', 'FileSaveCopyAs');
  Add('Save', 'File', 'FileSave');
  AssertEquals('Save copy as...;', Rows('sav copy'));
  AssertEquals('Save copy as...;', Rows('COPY  sav '));
  AssertEquals('', Rows('sav copyx'));
end;

procedure TTestPalette.WhereItSearches;
begin
  Add('Next', 'Tools/Compare', 'CompareNext');
  Add('Über', 'Hilfe', 'HelpAbout');
  AssertEquals('menu', 'Next;', Rows('compare next'));
  AssertEquals('whole command', 'Über;', Rows('helpabout'));
  AssertEquals('umlaut', 'Über;', Rows('üb'));
end;

procedure TTestPalette.BeginningOfWordsFirst;
begin
  Add('Unsaved', 'File', 'X');          // inside the name
  Add('Copy', 'File', 'EditSaveCopy');  // beginning of a word of the command
  Add('Auto save', 'File', 'Y');        // of the name
  Add('Save', 'File', 'Z');
  Add('Save all', 'File', 'Z2');        // the same: as in the menu
  AssertEquals('Save;Save all;Auto save;Copy;Unsaved;', Rows('save'));
end;

procedure TTestPalette.FilesBelowGreyLast;
begin
  Add('save.bin', 'C:\', '', pkFile);
  Add('Save', 'File', 'FileSave', pkCommand, False);
  Add('Unsaved', 'File', 'X');
  AssertEquals('Unsaved;save.bin;Save;', Rows('save'));
  AssertEquals('Unsaved;save.bin;Save;', Rows(''));
end;

procedure TTestPalette.RecentFirst;
begin
  Add('A', '', 'a');
  Add('B', '', 'b');
  Add('C', '', 'c', pkCommand, False);
  Add('D', '', 'd');
  FRecent.CommaText := 'd,gone,c,b';
  AssertEquals('D;B;|A;C;', Rows(''));
  AssertEquals('D;B;|A;C;', Rows('  '));
  AssertEquals('not in a search', 'D;', Rows('d'));
end;

procedure TTestPalette.RecentShowsTen;
var
  i, Recent: Integer;
begin
  for i := 1 to 15 do
  begin
    Add('N' + IntToStr(i), '', 'K' + IntToStr(i));
    FRecent.Insert(0, 'K' + IntToStr(i));
  end;
  AssertEquals(15, Length(PaletteRows(FItems, '', FRecent, Recent)));
  AssertEquals(10, Recent);
end;

procedure TTestPalette.RecentKeepsTwenty;
var
  i: Integer;
begin
  for i := 1 to 25 do
    PaletteRemember(FRecent, 'K' + IntToStr(i));
  AssertEquals(20, FRecent.Count);
  AssertEquals('K25', FRecent[0]);
  PaletteRemember(FRecent, 'K10');
  PaletteRemember(FRecent, '');
  AssertEquals(20, FRecent.Count);
  AssertEquals('K10', FRecent[0]);
  AssertEquals('once', 0, FRecent.IndexOf('K10'));
end;

{ TTestPaletteWindow }

function SomeItems: TPaletteItems;
begin
  SetLength(Result, 3);
  Result[0] := Default(TPaletteItem);
  Result[0].Name := 'Save';
  Result[0].Enabled := True;
  Result[0].CanChange := True;
  Result[1] := Result[0];
  Result[1].Name := 'data.bin';
  Result[1].Kind := pkFile;
  Result[1].CanChange := False;
  Result[2] := Result[0];
  Result[2].Name := 'Save all';
  Result[2].Enabled := False;
end;

procedure Press(D: TdlgPalette; Key: Word; Shift: TShiftState = []);
begin
  D.OnKeyDown(D, Key, Shift);
end;

procedure TTestPaletteWindow.Keys;
var
  D: TdlgPalette;
begin
  D := TdlgPalette.CreatePalette(SomeItems, nil);
  try
    AssertEquals(0, D.Current);
    Press(D, VK_UP);
    AssertEquals('stays at the first', 0, D.Current);
    Press(D, VK_DOWN);
    AssertEquals(1, D.Current);
    Press(D, VK_NEXT);
    AssertEquals('the last', 2, D.Current);
    Press(D, VK_DOWN);
    AssertEquals('stays at the last', 2, D.Current);
    Press(D, VK_PRIOR);
    AssertEquals(0, D.Current);
    Press(D, VK_RETURN);
    AssertEquals(mrOK, D.ModalResult);
  finally
    D.Free;
  end;
end;

procedure TTestPaletteWindow.GreyStaysOpen;
var
  D: TdlgPalette;
begin
  D := TdlgPalette.CreatePalette(SomeItems, nil);
  try
    Press(D, VK_DOWN);
    Press(D, VK_RETURN, [ssCtrl]);
    AssertEquals('a file has no shortcut', mrNone, D.ModalResult);
    Press(D, VK_DOWN);
    Press(D, VK_RETURN);
    AssertEquals('grey', mrNone, D.ModalResult);
    Press(D, VK_RETURN, [ssCtrl]);
    AssertEquals('its shortcut can be changed', mrOK, D.ModalResult);
  finally
    D.Free;
  end;
end;

procedure TTestPaletteWindow.Hint;
var
  D: TdlgPalette;
begin
  D := TdlgPalette.CreatePalette(SomeItems, nil);
  try
    AssertEquals('Enter runs it, Ctrl+Enter changes its shortcut', D.lbHint.Caption);
    Press(D, VK_DOWN);
    AssertEquals('Enter goes to it', D.lbHint.Caption);
    Press(D, VK_DOWN);
    AssertEquals('Not available now, Ctrl+Enter changes its shortcut', D.lbHint.Caption);
  finally
    D.Free;
  end;
end;

procedure TTestPaletteWindow.NothingFound;
var
  D: TdlgPalette;
begin
  D := TdlgPalette.CreatePalette(SomeItems, nil);
  try
    D.edSearch.Text := 'xyz';
    D.edSearch.OnChange(D.edSearch);
    AssertEquals(-1, D.Current);
    AssertEquals('Nothing found', D.lbHint.Caption);
    Press(D, VK_DOWN);
    Press(D, VK_RETURN);
    AssertEquals(mrNone, D.ModalResult);
    D.edSearch.Text := 'data';
    D.edSearch.OnChange(D.edSearch);
    AssertEquals(1, D.Current);
  finally
    D.Free;
  end;
end;

initialization
  RegisterTests([TTestPalette, TTestPaletteWindow]);

end.
