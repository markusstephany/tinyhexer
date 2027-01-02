(*
  Tiny Hexer - module: menus the user can hide
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the base of the tools, the recent files and the scripts menu
*)
unit uOptionalMenu;

{$mode delphi}

interface

uses
  uModules;

const
  SECTION_MENUS = 'Menus';

type
  TOptionalMenu = class(TModule)
  private
    FShown: Boolean;
  protected
    FHost: IModuleHost;
    // where the settings say whether the menu is shown
    class function OptionKey: string; virtual; abstract;
    procedure LoadList; virtual; abstract;
    procedure SaveList; virtual;
    // the entries, and whether the menu is visible (Shown)
    procedure Refresh; virtual; abstract;
  public
    procedure LoadSettings; override;
    procedure SaveSettings; override;
    procedure Show(Value: Boolean);
    property Shown: Boolean read FShown;
  end;

implementation

uses
  uPersistence;

procedure TOptionalMenu.LoadSettings;
begin
  FShown := LoadOptionInt(SECTION_MENUS, OptionKey, 1) <> 0;
  // a hidden list is neither read nor written
  if FShown then
    LoadList;
  Refresh;
end;

procedure TOptionalMenu.SaveSettings;
begin
  if FShown then
    SaveList;
end;

procedure TOptionalMenu.SaveList;
begin
end;

procedure TOptionalMenu.Show(Value: Boolean);
begin
  if Value = FShown then
    Exit;
  SaveSettings;
  SaveOptionInt(SECTION_MENUS, OptionKey, Ord(Value));
  LoadSettings;
end;

end.
