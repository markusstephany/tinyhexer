(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the info bar grows with its wrapped text: aligned to the bottom of a
  narrow window (like in the position list) the whole text must fit }
unit tcInfoBar;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, StdCtrls, fpcunit, testregistry,
  ExtCtrls, THPanels;

type
  TTestInfoBar = class(TTestCase)
  published
    procedure TextFitsAtAllWidths;
  end;

implementation

const
  // as in THPanels: padding and symbol size
  PAD = 12;
  ICON = 16;
  TEXT = 'Position 0x1E01F6 is not part of the data of "C:\Users\Someone\Documents\Жук_äö€_without_blanks.bin".';

{ the height the paint routine needs for the text at the current width }
function NeededHeight(Bar: TTHInfoBar): Integer;
var
  R: TRect;
begin
  Bar.Canvas.Font := Bar.Font;
  R := Rect(PAD + ICON + 10, PAD, Bar.Width - PAD, PAD);
  DrawTextW(Bar.Canvas.Handle, PWideChar(UnicodeString(Bar.Caption)), -1, R,
    DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  // the paint routine draws down to Height - PAD + 4
  Result := R.Bottom + PAD - 4;
end;

procedure TTestInfoBar.TextFitsAtAllWidths;
var
  F: TForm;
  Bar: TTHInfoBar;
  Lab: TLabel;
  P: TPanel;
  W, i: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    // off the screen, nothing to see
    F.BorderStyle := bsNone;
    F.ShowInTaskBar := stNever;
    F.SetBounds(-20000, -20000, 230, 300);
    F.Font.Height := -11;
    // an inner border: the client width of the parent is wider than the
    // room its children get (like the frame of the tool windows)
    P := TPanel.Create(F);
    P.Align := alClient;
    P.BevelOuter := bvNone;
    P.BorderWidth := 6;
    P.Parent := F;
    Lab := TLabel.Create(F);
    Lab.Align := alBottom;
    Lab.Caption := '1 item';
    Lab.Parent := P;
    Bar := TTHInfoBar.Create(F);
    Bar.Align := alBottom;
    Bar.BorderSpacing.Left := 8;
    Bar.BorderSpacing.Right := 8;
    Bar.Kind := ikWarning;
    Bar.Visible := False;
    Bar.Parent := P;
    F.Show;
    Bar.Caption := TEXT;
    Bar.Top := Lab.Top - Bar.Height;
    Bar.Visible := True;
    // the theme sets its font when the window is shown
    F.Font.Name := 'Segoe UI';
    F.Font.Height := -15;
    W := 180;
    while W <= 420 do
    begin
      F.ClientWidth := W;
      for i := 1 to 5 do
        Application.ProcessMessages;
      AssertEquals(Format('Breite %d: Balkenbreite', [W]), W - 28, Bar.Width);
      AssertTrue(Format('Breite %d: Höhe %d, gebraucht %d', [W, Bar.Height,
        NeededHeight(Bar)]), Bar.Height >= NeededHeight(Bar));
      AssertTrue(Format('Breite %d: Balken über der Anzahl', [W]), Bar.Top < Lab.Top);
      Inc(W, 15);
    end;
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TTestInfoBar);
end.
