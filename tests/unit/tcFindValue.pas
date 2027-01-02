(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the find dialog with a data type: the value becomes the bytes to find }
unit tcFindValue;

{$mode delphi}

interface

uses
  Classes, SysUtils, Forms, Controls, fpcunit, testregistry, uPersistence, fdlgFindReplace,
  THDataTypes, tcSettings;

type
  TTestFindValue = class(TTestCase)
  private
    FDlg: TdlgFindReplace;
    FScope: TConfigScope;
    procedure Choose(const Id: string; BigEndian: Boolean = False);
    // the hex text to find
    function Hex(const Value: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Values;
    procedure BigEndianValues;
    procedure EveryType;
    procedure NoValue;
    procedure NoCaseAndWildcard;
    procedure WholeCharacter;
    procedure HistoryKeepsWholeCharacter;
    procedure ReplaceValue;
    procedure ReplaceFollowsFind;
    procedure TextIsNoValue;
    procedure Controls_;
    procedure HistoryKeepsType;
    procedure OldHistory;
    procedure UnknownType;
    procedure GivenDataAreHex;
    procedure OrderIsKept;
    procedure SelectionIsTheRange;
    procedure WindowsWithoutOrder;
  end;

implementation

type
  TDlgAccess = class(TdlgFindReplace);

procedure TTestFindValue.SetUp;
begin
  UseSettings(GetTempDir + 'th_findvalue.json', FScope);
  FDlg := TdlgFindReplace.Create(nil);
end;

procedure TTestFindValue.TearDown;
begin
  FreeAndNil(FDlg);
  EndSettings(FScope);
end;

procedure TTestFindValue.Choose(const Id: string; BigEndian: Boolean);
begin
  FDlg.cbFindText.Checked := False;
  FDlg.cbRegExp.Checked := False;
  FDlg.cbTypeFind.ItemIndex := FDlg.cbTypeFind.Items.IndexOfObject(FindDataType(Id));
  FDlg.cbTypeFindChange(FDlg.cbTypeFind);
  FDlg.cbBigEndian.Checked := BigEndian;
end;

function TTestFindValue.Hex(const Value: string): string;
var
  R: TFindReplaceRec;
begin
  FDlg.cbFind.Text := Value;
  R := Default(TFindReplaceRec);
  FDlg.GetFindOptions(R);
  AssertFalse('hex, not text', R.BoolFindText);
  AssertEquals('both', R.StrTextToFind, R.StrDataToFind);
  Result := UpperCase(R.StrTextToFind);
end;

procedure TTestFindValue.Values;
begin
  Choose('u16');
  AssertEquals('D204', Hex('1234'));
  AssertEquals('hex number', '3412', Hex('$1234'));
  AssertEquals('blanks around', 'D204', Hex(' 1234 '));
  Choose('s32');
  AssertEquals('FEFFFFFF', Hex('-2'));
  Choose('float32');
  AssertEquals('0000803F', Hex('1'));
  Choose('guid');
  AssertEquals('33221100554477668899AABBCCDDEEFF', Hex('{00112233-4455-6677-8899-AABBCCDDEEFF}'));
  Choose('char');
  AssertEquals('blank', '20', Hex(QuotedStr(' ')));
end;

procedure TTestFindValue.BigEndianValues;
begin
  Choose('u32', True);
  AssertEquals('00000102', Hex('258'));
  // only its first three fields have an order
  Choose('guid', True);
  AssertEquals('00112233445566778899AABBCCDDEEFF', Hex('{00112233-4455-6677-8899-AABBCCDDEEFF}'));
end;

// what a type shows, it finds
procedure TTestFindValue.EveryType;
var
  i, k: Integer;
  B: TDataBytes;
  s, H: string;
  T: TDataType;
begin
  for i := 0 to DataTypeCount - 1 do
  begin
    T := DataTypes(i);
    for k := 0 to High(B) do
      B[k] := 65 - k;
    if not T.Valid(B) then
      FillChar(B, SizeOf(B), 0);
    if not T.Valid(B) then
      Continue;
    Choose(T.Id);
    s := T.ToText(B, dbDec);
    H := Hex(s);
    AssertEquals(T.Id, T.Size * 2, Length(H));
    // the text of an ole date is rounded, its bytes may differ
    for k := 0 to T.Size - 1 do
      B[k] := StrToInt('$' + Copy(H, k * 2 + 1, 2));
    AssertEquals(T.Id, s, T.ToText(B, dbDec));
  end;
end;

procedure TTestFindValue.NoValue;

  procedure Bad(const Id, Value: string);
  var
    Raised: Boolean;
  begin
    Choose(Id);
    Raised := False;
    try
      Hex(Value);
    except
      Raised := True;
    end;
    AssertTrue(Id + ' ' + Value, Raised);
  end;

begin
  Bad('u8', '256');
  Bad('u16', 'abc');
  Bad('unix32', 'yesterday');
  Bad('guid', '12');
end;

// 41 and 61 are different numbers
procedure TTestFindValue.NoCaseAndWildcard;
var
  R: TFindReplaceRec;
begin
  R := Default(TFindReplaceRec);
  FDlg.cbNoCase.Checked := True;
  FDlg.cbUseWildcard.Checked := True;
  FDlg.cbFind.Text := '65';
  Choose('u8');
  FDlg.GetFindOptions(R);
  AssertFalse('case', R.BoolIgnoreCase);
  AssertFalse('wildcard', R.BoolUseWildcard);
  FDlg.cbTypeFind.ItemIndex := 0;
  FDlg.cbTypeFindChange(FDlg.cbTypeFind);
  FDlg.GetFindOptions(R);
  AssertEquals('hex bytes as before', '65', R.StrTextToFind);
  AssertTrue('case again', R.BoolIgnoreCase);
  AssertTrue('wildcard again', R.BoolUseWildcard);
end;

// only a text has characters
procedure TTestFindValue.WholeCharacter;

  procedure Check(const Msg: string; CanCheck, Expected: Boolean);
  var
    R: TFindReplaceRec;
  begin
    R := Default(TFindReplaceRec);
    FDlg.GetFindOptions(R);
    AssertEquals(Msg + ': enabled', CanCheck, FDlg.cbWildcardIsChar.Enabled);
    AssertEquals(Msg, Expected, R.BoolWildcardIsChar);
  end;

begin
  FDlg.cbFindText.Checked := False;
  FDlg.cbUseWildcard.Checked := False;
  FDlg.cbRegExp.Checked := False;
  AssertFalse('off at first', FDlg.cbWildcardIsChar.Checked);
  Check('hex', False, False);
  FDlg.cbFindText.Checked := True;
  Check('text', False, False);
  FDlg.cbUseWildcard.Checked := True;
  Check('with a wildcard', True, False);
  FDlg.cbWildcardIsChar.Checked := True;
  Check('checked', True, True);
  FDlg.cbRegExp.Checked := True;
  Check('regular expression', False, False);
  FDlg.cbRegExp.Checked := False;
  FDlg.cbFindText.Checked := False;
  Check('hex again', False, False);
end;

procedure TTestFindValue.HistoryKeepsWholeCharacter;
begin
  TDlgAccess(FDlg).LoadState;
  FDlg.cbFindText.Checked := True;
  FDlg.cbUseWildcard.Checked := True;
  FDlg.cbWildcardIsChar.Checked := True;
  FDlg.cbFind.Text := 'a?';
  TDlgAccess(FDlg).SaveState;
  FDlg.cbWildcardIsChar.Checked := False;
  FDlg.cbFind.Text := 'b?';
  TDlgAccess(FDlg).SaveState;
  FDlg.Free;
  FDlg := TdlgFindReplace.Create(nil);
  TDlgAccess(FDlg).LoadState;
  AssertFalse('the last one', FDlg.cbWildcardIsChar.Checked);
  FDlg.cbFind.ItemIndex := 1;
  FDlg.cbFindClick(FDlg.cbFind);
  AssertEquals('a?', FDlg.cbFind.Text);
  AssertTrue('the older one', FDlg.cbWildcardIsChar.Checked);
  AssertEquals('no data type', 0, FDlg.cbTypeFind.ItemIndex);
end;

// the check marks of the order are not those of a text
procedure TTestFindValue.OrderIsKept;
var
  R: TFindReplaceRec;
begin
  R := Default(TFindReplaceRec);
  TDlgAccess(FDlg).LoadState;
  FDlg.GetFindOptions(R);
  AssertFalse('all off at first', R.BoolBackwards or R.BoolInSelection or R.BoolWrap);
  FDlg.cbFind.Text := '61';
  TDlgAccess(FDlg).SaveState;
  FDlg.cbFind.Text := '62';
  FDlg.cbBackwards.Checked := True;
  FDlg.cbWrap.Checked := True;
  TDlgAccess(FDlg).SaveState;
  FDlg.Free;
  FDlg := TdlgFindReplace.Create(nil);
  TDlgAccess(FDlg).LoadState;
  FDlg.cbFind.ItemIndex := 1;
  FDlg.cbFindClick(FDlg.cbFind);
  FDlg.GetFindOptions(R);
  AssertEquals('61', R.StrTextToFind);
  AssertTrue('backwards', R.BoolBackwards);
  AssertFalse('selection', R.BoolInSelection);
  AssertTrue('wrap', R.BoolWrap);
end;

// it does not become the text to find
procedure TTestFindValue.SelectionIsTheRange;
begin
  TDlgAccess(FDlg).LoadState;
  FDlg.cbFind.Text := '61';
  FDlg.cbInSelection.Checked := True;
  TDlgAccess(FDlg).SaveState;
  FDlg.Free;
  FDlg := TdlgFindReplace.Create(nil);
  FDlg.DataToFind := 'bcd';
  TDlgAccess(FDlg).LoadState;
  AssertEquals('61', FDlg.cbFind.Text);
  FDlg.cbInSelection.Checked := False;
  TDlgAccess(FDlg).SaveState;
  FDlg.Free;
  FDlg := TdlgFindReplace.Create(nil);
  FDlg.DataToFind := 'bcd';
  TDlgAccess(FDlg).LoadState;
  AssertEquals('626364', StringReplace(FDlg.cbFind.Text, ' ', '', [rfReplaceAll]));
end;

procedure TTestFindValue.WindowsWithoutOrder;
var
  R: TFindReplaceRec;
begin
  R := Default(TFindReplaceRec);
  FDlg.cbBackwards.Checked := True;
  FDlg.cbInSelection.Checked := True;
  FDlg.cbWrap.Checked := True;
  FDlg.NoSearchOrder(True);
  FDlg.GetFindOptions(R);
  AssertTrue('only the selection', R.BoolInSelection and not R.BoolBackwards and not R.BoolWrap);
  FDlg.NoSearchOrder(False);
  FDlg.GetFindOptions(R);
  AssertFalse('none', R.BoolInSelection or R.BoolBackwards or R.BoolWrap);
end;

procedure TTestFindValue.ReplaceValue;
var
  R: TFindReplaceRec;
begin
  R := Default(TFindReplaceRec);
  Choose('u16', True);
  FDlg.cbReplaceText.Checked := False;
  FDlg.cbReplace.Text := '258';
  FDlg.GetReplaceOptions(R);
  AssertEquals('0102', R.StrTextToReplace);
  AssertEquals('0102', R.StrDataToReplace);
  // removes what is found
  FDlg.cbReplace.Text := '';
  FDlg.GetReplaceOptions(R);
  AssertEquals('', R.StrTextToReplace);
end;

procedure TTestFindValue.ReplaceFollowsFind;
begin
  Choose('u32');
  AssertEquals(FDlg.cbTypeFind.ItemIndex, FDlg.cbTypeReplace.ItemIndex);
  FDlg.cbTypeReplace.ItemIndex := 0;
  FDlg.cbTypeFindChange(FDlg.cbTypeReplace);
  AssertTrue('not the other way', FDlg.cbTypeFind.ItemIndex > 0);
end;

procedure TTestFindValue.TextIsNoValue;
var
  R: TFindReplaceRec;
begin
  R := Default(TFindReplaceRec);
  Choose('u8');
  FDlg.cbFind.Text := '65';
  FDlg.cbFindText.Checked := True;
  FDlg.GetFindOptions(R);
  AssertEquals('65', R.StrTextToFind);
  AssertTrue(R.BoolFindText);
  FDlg.cbFindText.Checked := False;
  FDlg.cbRegExp.Checked := True;
  FDlg.GetFindOptions(R);
  AssertEquals('regular expression', '65', R.StrTextToFind);
end;

procedure TTestFindValue.Controls_;

  procedure Check(const Msg: string; Text, Value: Boolean);
  begin
    AssertEquals(Msg + ': text mode', Text, FDlg.cbModeFind.Visible);
    AssertEquals(Msg + ': type', not Text, FDlg.cbTypeFind.Visible);
    AssertEquals(Msg + ': wildcard', not Value and not FDlg.cbRegExp.Checked, FDlg.edWildcard.Enabled);
    AssertEquals(Msg + ': case', not Value, FDlg.cbNoCase.Enabled);
    AssertEquals(Msg + ': order', Value, FDlg.cbBigEndian.Enabled);
  end;

begin
  Choose('u8');
  Check('value', False, True);
  FDlg.cbTypeFind.ItemIndex := 0;
  FDlg.cbTypeFindChange(FDlg.cbTypeFind);
  Check('hex', False, False);
  FDlg.cbFindText.Checked := True;
  Check('text', True, False);
  FDlg.cbFindText.Checked := False;
  FDlg.cbRegExp.Checked := True;
  Check('regular expression', True, False);
end;

procedure TTestFindValue.HistoryKeepsType;
begin
  TDlgAccess(FDlg).LoadState;
  Choose('float64', True);
  FDlg.cbFind.Text := '1.5';
  FDlg.cbReplace.Text := '2.5';
  TDlgAccess(FDlg).SaveState;
  Choose('u8');
  FDlg.cbFind.Text := '7';
  TDlgAccess(FDlg).SaveState;
  FDlg.Free;
  FDlg := TdlgFindReplace.Create(nil);
  TDlgAccess(FDlg).LoadState;
  AssertEquals('the last one', '7', FDlg.cbFind.Text);
  AssertTrue('its type', FDlg.cbTypeFind.Items.Objects[FDlg.cbTypeFind.ItemIndex] = FindDataType('u8'));
  AssertFalse('its order', FDlg.cbBigEndian.Checked);
  AssertEquals('1.5', FDlg.cbFind.Items[1]);
  FDlg.cbFind.ItemIndex := 1;
  FDlg.cbFindClick(FDlg.cbFind);
  AssertTrue('the older type',
    FDlg.cbTypeFind.Items.Objects[FDlg.cbTypeFind.ItemIndex] = FindDataType('float64'));
  AssertTrue('the older order', FDlg.cbBigEndian.Checked);
  AssertEquals('2.5', FDlg.cbReplace.Items[FDlg.cbReplace.Items.IndexOf('2.5')]);
end;

// lines of the versions before
procedure TTestFindValue.OldHistory;
begin
  SaveConfigString(FDlg, 'Find', '');
  TDlgAccess(FDlg).LoadState;
  FDlg.cbFind.Text := '61 62';
  FDlg.cbFindText.Checked := False;
  FDlg.cbNoCase.Checked := True;
  TDlgAccess(FDlg).SaveState;
  AssertEquals('0', IntToStr(PtrInt(FDlg.cbFind.Items.Objects[0]) shr 40));
  TDlgAccess(FDlg).LoadState;
  AssertEquals('61 62', FDlg.cbFind.Text);
  AssertEquals('hex', 0, FDlg.cbTypeFind.ItemIndex);
  AssertTrue(FDlg.cbNoCase.Checked);
end;

procedure TTestFindValue.UnknownType;
var
  Text: string;
  Config: PtrInt;
begin
  AssertFalse(ReadStoredLine('|0000020000000045gone:12', Text, Config));
  AssertTrue(ReadStoredLine('|0000020000000045u8:12', Text, Config));
  AssertEquals('12', Text);
  // a colon is nothing special without a type
  AssertTrue(ReadStoredLine('|0000000000000045u8:12', Text, Config));
  AssertEquals('u8:12', Text);
  AssertTrue(ReadStoredLine('plain', Text, Config));
  AssertEquals('plain', Text);
end;

// the selection of an editor or the value editor
procedure TTestFindValue.GivenDataAreHex;
var
  R: TFindReplaceRec;
begin
  R := Default(TFindReplaceRec);
  Choose('u32');
  FDlg.DataToFind := #1#2;
  FDlg.GetFindOptions(R);
  AssertEquals('0102', R.StrTextToFind);
  AssertEquals(0, FDlg.cbTypeFind.ItemIndex);
end;

initialization
  RegisterTest(TTestFindValue);

end.
