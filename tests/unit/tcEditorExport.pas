(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

// the rows of an editor as html and text (uEditorExport)
unit tcEditorExport;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, fpcunit, testregistry, THCharsets, THHexEditorEx, uEditorExport;

type
  TTestEditorExport = class(TTestCase)
  private
    FForm: TForm;
    FEd: TTHHexEditorEx;
    FCalls: Integer;
    FStyles: string;
    procedure Load(const Data: RawByteString);
    function Row(Part: TRowPart; Start, Count: Int64): RawByteString;
    // hex and characters of a row
    function Text(Start, Count: Int64): RawByteString;
    procedure CancelLater(Sender: TObject; Progress: Byte; var Cancel: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure PartNames;
    procedure PlainRow;
    procedure PartOfData;
    procedure RowOutside;
    procedure Utf8Text;
    procedure UnicodeView;
    procedure UnicodeViewPart;
    procedure HtmlEscapes;
    procedure HtmlColors;
    procedure Rulers;
    procedure ClipboardPositions;
    procedure ClipboardUnicodePart;
    procedure ClipboardCancelled;
  end;

implementation

procedure TTestEditorExport.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FEd := TTHHexEditorEx.Create(FForm);
  FEd.Parent := FForm;
  FEd.BytesPerRow := 4;
  FEd.BytesPerColumn := 2;
  FEd.ShowRuler := False;
  FStyles := '';
end;

procedure TTestEditorExport.TearDown;
begin
  FForm.Free;
end;

procedure TTestEditorExport.Load(const Data: RawByteString);
var
  S: TMemoryStream;
begin
  S := TMemoryStream.Create;
  try
    S.WriteBuffer(Data[1], Length(Data));
    S.Position := 0;
    FEd.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

function TTestEditorExport.Row(Part: TRowPart; Start, Count: Int64): RawByteString;
begin
  Result := ViewRow(FEd, Part, Start, Count, FStyles);
end;

function TTestEditorExport.Text(Start, Count: Int64): RawByteString;
begin
  Result := Row(rpHex, Start, Count) + ' - ' + Row(rpText, Start, Count);
end;

procedure TTestEditorExport.CancelLater(Sender: TObject; Progress: Byte;
  var Cancel: Boolean);
begin
  Inc(FCalls);
  Cancel := Progress > 20;
end;

procedure TTestEditorExport.PartNames;
var
  P: TRowPart;
begin
  AssertTrue(FindRowPart('HexHtml', P) and (P = rpHexHtml));
  AssertTrue(FindRowPart('offset', P) and (P = rpOffset));
  AssertFalse(FindRowPart('rtf', P));
  AssertFalse(FindRowPart('', P));
end;

procedure TTestEditorExport.PlainRow;
begin
  Load('abcd');
  AssertEquals('6162 6364 - abcd', Text(0, 4));
end;

procedure TTestEditorExport.PartOfData;
begin
  Load('abcdefgh');
  AssertEquals('6263 64   - bcd ', Text(1, 3));
end;

procedure TTestEditorExport.RowOutside;
begin
  Load('abcdef');
  AssertEquals('', Row(rpHex, 6, 1));
  AssertEquals('', Row(rpHex, -1, 1));
  AssertEquals('the last row', '6566      - ef  ', Text(4, 100));
end;

procedure TTestEditorExport.Utf8Text;
begin
  Load(#$E4#$20#$3D#$D8#$00#$DE);
  AssertEquals('E420 3DD8 - '#$C3#$A4' =', Copy(Text(0, 4), 1, 16));
  // two units of utf-16 are one character
  FEd.Charset := csUtf16LE;
  AssertEquals('3DD8 00DE - '#$F0#$9F#$98#$80, Text(2, 4));
  // it takes two cells, what follows keeps its place
  Load(#$3D#$D8#$00#$DE'x'#0);
  FEd.BytesPerRow := 8;
  AssertEquals(#$F0#$9F#$98#$80'x ', Row(rpText, 0, 6));
end;

procedure TTestEditorExport.UnicodeView;
begin
  Load('a'#0'b'#0);
  FEd.Charset := csUtf16LE;
  // the last byte is odd: that was an error
  AssertEquals('6100 6200 - ab', Text(0, 4));
end;

procedure TTestEditorExport.UnicodeViewPart;
begin
  Load('a'#0'b'#0);
  FEd.Charset := csUtf16LE;
  AssertEquals('nothing behind the part', '6100      - a ', Text(0, 2));
end;

procedure TTestEditorExport.HtmlEscapes;
begin
  Load('<&>b');
  AssertEquals('&lt;&amp;&gt;b', Row(rpTextHtml, 0, 4));
  AssertEquals('as it is', '<&>b', Row(rpText, 0, 4));
end;

procedure TTestEditorExport.HtmlColors;
var
  Old: string;
begin
  Load('abcd');
  FEd.Colors.EvenColumn := $112233;
  FEd.Colors.OddColumn := $445566;
  AssertEquals('<i class=d>6162 </i>6364', Row(rpHexHtml, 0, 4));
  AssertEquals('blanks without a color', '<i class=d>6162 </i>    ', Row(rpHexHtml, 0, 2));
  AssertTrue('even', Pos('.h{color:#332211;', FStyles) > 0);
  AssertTrue('odd', Pos('.d{color:#665544;', FStyles) > 0);
  Old := FStyles;
  Row(rpHexHtml, 0, 4);
  AssertEquals('nothing twice', Old, FStyles);
end;

procedure TTestEditorExport.Rulers;
begin
  Load('abcd');
  FEd.ShowRuler := True;
  AssertEquals('as wide as the row', Length(Row(rpHex, 0, 4)), Length(Row(rpRuler, 0, 4)));
  AssertEquals(4, Length(Row(rpRulerText, 0, 4)));
  AssertTrue(Row(rpOffset, 0, 4) <> '');
end;

procedure TTestEditorExport.ClipboardPositions;
var
  S: RawByteString;

  function Value(const AName: string): Integer;
  begin
    Result := StrToInt(Copy(S, Pos(AName + ':', S) + Length(AName) + 1, 10));
  end;

begin
  Load('<&cd');
  S := ViewForClipboard(FEd, 'a<b', 0, 4, nil);
  AssertEquals('Version:0.9', Copy(S, 1, 11));
  AssertEquals('<!DOCTYPE', Copy(S, Value('StartHTML') + 1, 9));
  AssertEquals('<table', Copy(S, Value('StartFragment') + 1, 6));
  AssertEquals('end of the data', Length(S), Value('EndHTML'));
  AssertEquals('</table><!--EndFragment-->',
    Copy(S, Value('EndFragment') - 25, 26));
  AssertTrue('title', Pos('<title>a&lt;b (', S) > 0);
  AssertTrue('data', Pos('>&lt;</td>', S) > 0);
  AssertTrue('data', Pos('>&amp;</td>', S) > 0);
end;

// the characters behind the part were there, too
procedure TTestEditorExport.ClipboardUnicodePart;
var
  S: RawByteString;
begin
  Load('x'#0'y'#0'z'#0'w'#0);
  FEd.BytesPerRow := 8;
  FEd.Charset := csUtf16LE;
  S := ViewForClipboard(FEd, '', 0, 4, nil);
  AssertTrue('x', Pos('>x</td>', S) > 0);
  AssertTrue('y', Pos('>y</td>', S) > 0);
  AssertEquals('z', 0, Pos('>z</td>', S));
  AssertEquals('w', 0, Pos('>w</td>', S));
end;

procedure TTestEditorExport.ClipboardCancelled;
begin
  Load(StringOfChar('x', 400));
  FCalls := 0;
  try
    ViewForClipboard(FEd, '', 0, 400, CancelLater);
  except
    on EAbort do
    begin
      AssertTrue('stopped early', FCalls < 50);
      Exit;
    end;
  end;
  Fail('not cancelled');
end;

initialization
  RegisterTest(TTestEditorExport);

end.
