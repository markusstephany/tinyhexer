(*
  Tiny Hexer - module: all data types in scripts, their values as text
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uDataValues;

{$mode delphi}

interface

uses
  uModules, uPlugins, THDataTypes;

type
  TDataValues = class(TModule)
  private
    function TypeOf(Sender: TCustomPlugin; const Arg: TPluginVar): TDataType;
    procedure ToValue(Sender: TCustomPlugin; const Args: TPluginVars; BigEndian: Boolean;
      var Res: TPluginVar);
    procedure ToData(Sender: TCustomPlugin; const Args: TPluginVars; BigEndian: Boolean;
      var Res: TPluginVar);
    procedure DataToValue(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure DataToValueBE(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure ValueToData(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure ValueToDataBE(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

implementation

uses
  SysUtils, uCmdEffect, uExpression;

resourcestring
  STR_DATAVALUE_TYPE = 'Unknown data type: "%s"';
  STR_DATAVALUE_INVALID = 'Not a valid value of the data type "%s"';

procedure SetText(var Res: TPluginVar; const S: string);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkText;
  Res.T_Value := S;
end;

// without a value: the text of the script for this case, otherwise an error
procedure NoValue(Sender: TCustomPlugin; T: TDataType; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  if Length(Args) < 3 then
    Sender.Error(STR_DATAVALUE_INVALID, T.Id, PLUGIN_ERROR_PARAMS);
  SetText(Res, Sender.TextVarValue(Args[2]));
end;

// False if the text is no value; an empty one is none, other than in the fields of dialogs
function TryFromText(T: TDataType; const S: string; var B): Boolean;
begin
  Result := Trim(S) <> '';
  if Result then
    try
      T.FromText(S, dbDec, B);
    except
      on E: Exception do
        if (E is EDataValue) or (E is EConvertError) or (E is EMathError) then
          Result := False
        else
          raise;
    end;
end;

{ TDataValues }

class function TDataValues.Name: string;
begin
  Result := 'datavalues';
end;

procedure TDataValues.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('DATA2VALUE', 2, 3, vkText, DataToValue, nil, [ceCompute]);
  Script.AddExtFunc('DATA2VALUEBE', 2, 3, vkText, DataToValueBE, nil, [ceCompute]);
  Script.AddExtFunc('VALUE2DATA', 2, 3, vkText, ValueToData, nil, [ceCompute]);
  Script.AddExtFunc('VALUE2DATABE', 2, 3, vkText, ValueToDataBE, nil, [ceCompute]);
end;

function TDataValues.TypeOf(Sender: TCustomPlugin; const Arg: TPluginVar): TDataType;
var
  Id: string;
begin
  Id := Sender.TextVarValue(Arg);
  Result := FindDataType(Id);
  if Result = nil then
    Sender.Error(STR_DATAVALUE_TYPE, Id, PLUGIN_ERROR_PARAMS);
end;

procedure TDataValues.ToValue(Sender: TCustomPlugin; const Args: TPluginVars;
  BigEndian: Boolean; var Res: TPluginVar);
var
  T: TDataType;
  S: string;
  B: TDataBytes;
begin
  S := Sender.TextVarValue(Args[0]);
  T := TypeOf(Sender, Args[1]);
  if Length(S) = T.Size then
  begin
    Move(S[1], B, T.Size);
    if BigEndian then
      T.ChangeOrder(B);
    if T.Valid(B) then
    begin
      SetText(Res, T.ToText(B, dbDec));
      Exit;
    end;
  end;
  NoValue(Sender, T, Args, Res);
end;

procedure TDataValues.ToData(Sender: TCustomPlugin; const Args: TPluginVars;
  BigEndian: Boolean; var Res: TPluginVar);
var
  T: TDataType;
  S, Text: string;
  B: TDataBytes;
begin
  Text := Sender.TextVarValue(Args[0]);
  T := TypeOf(Sender, Args[1]);
  if not TryFromText(T, Text, B) then
  begin
    NoValue(Sender, T, Args, Res);
    Exit;
  end;
  if BigEndian then
    T.ChangeOrder(B);
  SetString(S, PChar(@B), T.Size);
  SetText(Res, S);
end;

procedure TDataValues.DataToValue(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  ToValue(Sender, Args, False, Res);
end;

procedure TDataValues.DataToValueBE(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  ToValue(Sender, Args, True, Res);
end;

procedure TDataValues.ValueToData(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  ToData(Sender, Args, False, Res);
end;

procedure TDataValues.ValueToDataBE(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  ToData(Sender, Args, True, Res);
end;

initialization
  RegisterModule(TDataValues);

end.
