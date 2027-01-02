(*
  Tiny Hexer - the script functions of the main window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  their names, parameters and results, so that a script can also be compiled
  without the main window (uScriptCheck). modules add theirs (uModules)
*)
unit uHostFuncs;

{$mode delphi}

interface

uses
  uPlugins, uExpression, uCmdEffect;

type
  THostFunc = record
    Name: string;
    MinP, MaxP: Integer;
    Kind: TPluginVarKind;
  end;

const
  HOST_FUNCS: array[0..39] of THostFunc = (
    (Name: 'ASKFINDOPTIONS'; MinP: 5; MaxP: 7; Kind: vkByte),
    (Name: 'CURRENTFILE'; MinP: 0; MaxP: 0; Kind: vkText),
    (Name: 'CURRENTWINDOW'; MinP: 0; MaxP: 0; Kind: vkLongWord),
    (Name: 'COMPARE_COUNT'; MinP: 0; MaxP: 0; Kind: vkLongWord),
    (Name: 'COMPARE_START'; MinP: 1; MaxP: 1; Kind: vkLongWord),
    (Name: 'COMPARE_END'; MinP: 1; MaxP: 1; Kind: vkLongWord),
    (Name: 'FILE_COUNT'; MinP: 0; MaxP: 0; Kind: vkLongWord),
    (Name: 'FILES'; MinP: 1; MaxP: 1; Kind: vkText),
    (Name: 'WINDOWS'; MinP: 1; MaxP: 1; Kind: vkLongWord),
    (Name: 'WINDOWTITLE'; MinP: 1; MaxP: 1; Kind: vkText),
    (Name: 'POSITION_COUNT'; MinP: 0; MaxP: 0; Kind: vkLongWord),
    (Name: 'POSITIONS'; MinP: 1; MaxP: 1; Kind: vkSigQWord),
    (Name: 'POSITION_DESC'; MinP: 0; MaxP: 0; Kind: vkText),
    (Name: 'POSITION_ADD'; MinP: 1; MaxP: 2; Kind: vkSigQWord),
    (Name: 'POSITION_SELECTED'; MinP: 1; MaxP: 3; Kind: vkByte),
    (Name: 'SELECTEDITORFILE'; MinP: 2; MaxP: 5; Kind: vkText),
    (Name: 'NODIALOGS'; MinP: 0; MaxP: 1; Kind: vkByte),
    (Name: 'TEXTLINECOUNT'; MinP: 1; MaxP: 1; Kind: vkLongWord),
    (Name: 'TEXTLINE'; MinP: 2; MaxP: 2; Kind: vkText),
    (Name: 'TEXTREPLACE'; MinP: 3; MaxP: 3; Kind: vkText),
    (Name: 'ASKSAVEFILENAME'; MinP: 0; MaxP: 4; Kind: vkText),
    (Name: 'ASKOPENFILENAME'; MinP: 0; MaxP: 3; Kind: vkText),
    (Name: 'INPUT'; MinP: 1; MaxP: 3; Kind: vkText),
    (Name: 'INPUTNUMBER'; MinP: 1; MaxP: 3; Kind: vkSigQWord),
    (Name: 'GETTEMPFILENAME'; MinP: 0; MaxP: 0; Kind: vkText),
    (Name: 'ASKDIRECTORY'; MinP: 0; MaxP: 2; Kind: vkText),
    (Name: 'INSTANCE_FIND'; MinP: 1; MaxP: 2; Kind: vkByte),
    (Name: 'INSTANCE_NAME'; MinP: 0; MaxP: 0; Kind: vkText),
    (Name: 'INSTANCE_START'; MinP: 0; MaxP: 1; Kind: vkByte),
    (Name: 'ESCAPEHTML'; MinP: 1; MaxP: 3; Kind: vkText),
    (Name: 'BASE64ENCODE'; MinP: 1; MaxP: 2; Kind: vkText),
    (Name: 'BASE64DECODE'; MinP: 1; MaxP: 2; Kind: vkText),
    (Name: 'VIEWROW'; MinP: 3; MaxP: 4; Kind: vkText),
    (Name: 'NUMBERTEXT'; MinP: 1; MaxP: 1; Kind: vkText),
    (Name: 'TOOLWINDOW_COUNT'; MinP: 0; MaxP: 0; Kind: vkLongWord),
    (Name: 'TOOLWINDOWS'; MinP: 1; MaxP: 1; Kind: vkText),
    (Name: 'TOOLWINDOW'; MinP: 2; MaxP: 3; Kind: vkText),
    (Name: 'TOOLWINDOW_LAYOUT'; MinP: 0; MaxP: 0; Kind: vkText),
    (Name: 'EDITOR_COLORS_LIGHT'; MinP: 0; MaxP: 0; Kind: vkText),
    (Name: 'EDITOR_COLORS_DARK'; MinP: 0; MaxP: 0; Kind: vkText));

// raises an exception if Name is not in HOST_FUNCS. PutEffects: of setting it
procedure AddHostFunc(Script: TCustomPlugin; const Name: string;
  Get: TPluginFunc; Put: TPluginSetVar = nil; PutEffects: TCmdEffects = [ceCompute]);
// all of them, only to compile: they cannot be called
procedure AddHostFuncNames(Script: TCustomPlugin);

implementation

uses
  SysUtils;

procedure AddFunc(Script: TCustomPlugin; const F: THostFunc;
  Get: TPluginFunc; Put: TPluginSetVar; PutEffects: TCmdEffects);
var
  Effects: TCmdEffects;
begin
  Effects := [ceCompute];
  // the only one that returns data of the editor
  if F.Name = 'VIEWROW' then
    Effects := [ceEditorRead];
  Script.AddExtFunc(F.Name, F.MinP, F.MaxP, F.Kind, Get, Put, Effects, PutEffects);
end;

procedure AddHostFunc(Script: TCustomPlugin; const Name: string;
  Get: TPluginFunc; Put: TPluginSetVar; PutEffects: TCmdEffects);
var
  F: THostFunc;
begin
  for F in HOST_FUNCS do
    if F.Name = Name then
    begin
      AddFunc(Script, F, Get, Put, PutEffects);
      Exit;
    end;
  raise Exception.CreateFmt('%s is not in HOST_FUNCS', [Name]);
end;

procedure AddHostFuncNames(Script: TCustomPlugin);
var
  F: THostFunc;
begin
  for F in HOST_FUNCS do
    AddFunc(Script, F, nil, nil, [ceCompute]);
end;

end.
