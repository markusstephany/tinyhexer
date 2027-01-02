(*
  Tiny Hexer - the settings an export script asks for
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  option setting, "<name>, <kind>, <default>[, file]: <caption>"

  kind: choice A|B|C, yesno, number <lowest>..<highest> or text. a default in parentheses
  is only shown in the empty field, the value is '' then. file: the value belongs to the file, the
  dialog does not keep it
*)
unit uFormatSettings;

{$mode delphi}

interface

uses
  SysUtils;

type
  TFormatSettingKind = (skChoice, skYesNo, skNumber, skText);

  TFormatSetting = record
    Name, Text: string;
    Kind: TFormatSettingKind;
    Default: string;       // as the script gets it
    Hint: string;          // what '' means
    Choices: TStringArray;
    Min, Max: Int64;
    OfFile: Boolean;
  end;
  TFormatSettingList = array of TFormatSetting;

// S without the quotes; False: not understood, or the name is there already
function AddFormatSetting(var List: TFormatSettingList; const S: string): Boolean;
{ as the script gets it: a choice as it is written there, 1 or 0, a decimal number. False:
  not allowed }
function CheckSettingValue(const Setting: TFormatSetting; var Value: string): Boolean;
function DefaultSettingValues(const List: TFormatSettingList): TStringArray;
// Arg is name=value. raises if there is no such setting or value
procedure TakeSettingValue(const List: TFormatSettingList; var Values: TStringArray; const Arg: string);
// what is wrong with a value
function SettingError(const Setting: TFormatSetting; const Value: string): string;

{ to keep them: name=value, without the ones of the file; what does not fit any
  more is left out }
function SettingsToText(const List: TFormatSettingList; const Values: TStringArray): string;
procedure SettingsFromText(const List: TFormatSettingList; var Values: TStringArray; const S: string);

implementation

uses
  Classes, uToolSpec;

resourcestring
  STR_SETTING_UNKNOWN = 'Unknown setting: %s';
  STR_SETTING_CHOICE = '%s: "%s" is not one of %s';
  STR_SETTING_YESNO = '%s: "%s" is neither yes nor no';
  STR_SETTING_NUMBER = '%s: "%s" is not a number from %d to %d';

function IndexOfSetting(const List: TFormatSettingList; const Name: string): Integer;
begin
  for Result := 0 to High(List) do
    if SameText(List[Result].Name, Name) then
      Exit;
  Result := -1;
end;

function TakeKind(var Setting: TFormatSetting; const S: string): Boolean;
var
  Word, Rest: string;
  i: Integer;
begin
  Word := LowerCase(S);
  Rest := '';
  i := Pos(' ', S);
  if i > 0 then
  begin
    Word := LowerCase(Copy(S, 1, i - 1));
    Rest := Trim(Copy(S, i + 1, MaxInt));
  end;
  Result := False;
  if Word = 'choice' then
  begin
    Setting.Kind := skChoice;
    Setting.Choices := Rest.Split(['|']);
    for i := 0 to High(Setting.Choices) do
    begin
      Setting.Choices[i] := Trim(Setting.Choices[i]);
      if Setting.Choices[i] = '' then
        Exit;
    end;
    Result := Length(Setting.Choices) > 1;
  end
  else if Word = 'number' then
  begin
    Setting.Kind := skNumber;
    i := Pos('..', Rest);
    Result := (i > 0) and TryStrToInt64(Trim(Copy(Rest, 1, i - 1)), Setting.Min) and
      TryStrToInt64(Trim(Copy(Rest, i + 2, MaxInt)), Setting.Max) and (Setting.Min <= Setting.Max);
  end
  else if Rest = '' then
  begin
    Result := True;
    if Word = 'yesno' then
      Setting.Kind := skYesNo
    else if Word = 'text' then
      Setting.Kind := skText
    else
      Result := False;
  end;
end;

function AddFormatSetting(var List: TFormatSettingList; const S: string): Boolean;
var
  N: TFormatSetting;
  Parts: TStringArray;
  Colon: Integer;
begin
  Result := False;
  N := Default(TFormatSetting);
  Colon := Pos(':', S);
  if Colon = 0 then
    Exit;
  N.Text := Trim(Copy(S, Colon + 1, MaxInt));
  Parts := Copy(S, 1, Colon - 1).Split([',']);
  if (N.Text = '') or not (Length(Parts) in [3, 4]) then
    Exit;
  N.Name := Parts[0];
  if not TakeToolName(N.Name) or (IndexOfSetting(List, N.Name) >= 0) or
    not TakeKind(N, Trim(Parts[1])) then
    Exit;
  N.Default := Trim(Parts[2]);
  if (N.Kind in [skNumber, skText]) and (Length(N.Default) > 1) and (N.Default[1] = '(') and
    (N.Default[Length(N.Default)] = ')') then
  begin
    N.Hint := Copy(N.Default, 2, Length(N.Default) - 2);
    N.Default := '';
  end
  else if not CheckSettingValue(N, N.Default) then
    Exit;
  if Length(Parts) = 4 then
  begin
    N.OfFile := SameText(Trim(Parts[3]), 'file');
    if not N.OfFile then
      Exit;
  end;
  SetLength(List, Length(List) + 1);
  List[High(List)] := N;
  Result := True;
end;

function CheckSettingValue(const Setting: TFormatSetting; var Value: string): Boolean;
var
  S: string;
  N: Int64;
begin
  S := Trim(Value);
  case Setting.Kind of
    skChoice:
      begin
        for Value in Setting.Choices do
          if SameText(S, Value) then
            Exit(True);
        Value := S;
        Result := False;
      end;
    skYesNo:
      begin
        Result := True;
        if (S = '1') or SameText(S, 'yes') then
          Value := '1'
        else if (S = '0') or SameText(S, 'no') then
          Value := '0'
        else
          Result := False;
      end;
    skNumber:
      begin
        // left empty only where the script knows what that means
        if S = '' then
        begin
          Value := '';
          Exit(Setting.Hint <> '');
        end;
        Result := TryStrToInt64(S, N) and (N >= Setting.Min) and (N <= Setting.Max);
        if Result then
          Value := IntToStr(N);
      end;
  else
    Result := True;
  end;
end;

function DefaultSettingValues(const List: TFormatSettingList): TStringArray;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(List));
  for i := 0 to High(List) do
    Result[i] := List[i].Default;
end;

function SettingError(const Setting: TFormatSetting; const Value: string): string;
begin
  case Setting.Kind of
    skChoice: Result := Format(STR_SETTING_CHOICE, [Setting.Text, Value, string.Join(', ', Setting.Choices)]);
    skYesNo: Result := Format(STR_SETTING_YESNO, [Setting.Text, Value]);
  else
    Result := Format(STR_SETTING_NUMBER, [Setting.Text, Value, Setting.Min, Setting.Max]);
  end;
end;

procedure TakeSettingValue(const List: TFormatSettingList; var Values: TStringArray; const Arg: string);
var
  i, P: Integer;
  V: string;
begin
  P := Pos('=', Arg);
  i := -1;
  if P > 0 then
    i := IndexOfSetting(List, Trim(Copy(Arg, 1, P - 1)));
  if i < 0 then
    raise Exception.CreateFmt(STR_SETTING_UNKNOWN, [Arg]);
  V := Copy(Arg, P + 1, MaxInt);
  if not CheckSettingValue(List[i], V) then
    raise Exception.Create(SettingError(List[i], V));
  Values[i] := V;
end;

function SettingsToText(const List: TFormatSettingList; const Values: TStringArray): string;
var
  L: TStringList;
  i: Integer;
begin
  L := TStringList.Create;
  try
    for i := 0 to High(List) do
      if not List[i].OfFile then
        L.Add(List[i].Name + '=' + Values[i]);
    Result := L.CommaText;
  finally
    L.Free;
  end;
end;

procedure SettingsFromText(const List: TFormatSettingList; var Values: TStringArray; const S: string);
var
  L: TStringList;
  i, j: Integer;
  V: string;
begin
  L := TStringList.Create;
  try
    L.CommaText := S;
    for i := 0 to High(List) do
    begin
      j := L.IndexOfName(List[i].Name);
      if (j < 0) or List[i].OfFile then
        Continue;
      V := L.ValueFromIndex[j];
      if CheckSettingValue(List[i], V) then
        Values[i] := V;
    end;
  finally
    L.Free;
  end;
end;

end.
