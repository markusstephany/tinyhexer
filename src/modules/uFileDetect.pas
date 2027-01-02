(*
  Tiny Hexer - module: does a file have this format?
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the script function FILEDETECT(rule, file[, start]): how precisely the rule, in
  the form of OPTION DETECT (uDetect), fits; 0: not at all
*)
unit uFileDetect;

{$mode delphi}

interface

implementation

uses
  SysUtils, uModules, uPlugins, uCmdEffect, uExpression, uDetect, uUtils;

resourcestring
  STR_DETECT_RULE = 'This does not describe a format: %s';
  STR_DETECT_START = 'This position is not in the data: %s';

type
  TFileDetect = class(TModule)
  private
    procedure FileDetect(Sender: TCustomPlugin; const Args: TPluginVars;
      var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

  TDetectFile = class(TPluginFile)
  public
    function ReadAt(APos: Int64; var Buffer; Count: Integer): Boolean;
  end;

{ TDetectFile }

function TDetectFile.ReadAt(APos: Int64; var Buffer; Count: Integer): Boolean;
begin
  Result := APos <= Size - Count;
  if not Result then
    Exit;
  Position := APos;
  Result := Read(Buffer, Count) = Count;
end;

{ TFileDetect }

class function TFileDetect.Name: string;
begin
  Result := 'filedetect';
end;

procedure TFileDetect.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('FILEDETECT', 2, 3, vkLongWord, FileDetect, nil,
    [ceEditorRead, ceFileRead]);
end;

procedure TFileDetect.FileDetect(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  Rules: TDetectRules;
  F: TDetectFile;
  Start: Int64;
  Source: TDetectSource;
begin
  Rules := nil;
  SetLength(Rules, 1);
  if not TextToDetect(Sender.TextVarValue(Args[0]), Rules[0]) then
    Sender.Error(STR_DETECT_RULE, Sender.TextVarValue(Args[0]), PLUGIN_ERROR_PARAMS);
  Start := 0;
  if Length(Args) > 2 then
    Start := Sender.OrdinalVarValue(Args[2]);
  F := TDetectFile.Create(Sender, Sender.TextVarValue(Args[1]), 'r');
  try
    if (Start < 0) or (Start > F.Size) then
      Sender.Error(STR_DETECT_START, IntToStr(Start), PLUGIN_ERROR_PARAMS);
    Source := dsFile;
    if F.IsSpecial then
      Source := KindToSource(F.TextProp('SourceKind'));
    Res.Kind := vkLongWord;
    Res.L_Value := DetectScore(Rules, DetectData(F.ReadAt, Source, Start));
  finally
    F.Free;
  end;
end;

initialization
  RegisterModule(TFileDetect);

end.
