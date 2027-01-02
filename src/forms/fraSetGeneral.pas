(*
  Tiny Hexer - settings page: general
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetGeneral;

{$MODE DELPHI}

interface

uses
  StdCtrls, THFields, uGlobalOptions, uSettingsPages;

type
  TGeneralSettings = class(TGlobalPage)
    lbHeadStartup: TLabel;
    cbNewWindow: TCheckBox;
    cbMultiInst: TCheckBox;
    cbExplorerIntegration: TCheckBox;
    lbHeadWindows: TLabel;
    cbMaximizeChildren: TCheckBox;
    cbSynchronizeDoTile: TCheckBox;
    cbWheelZoom: TCheckBox;
    cbNotify: TCheckBox;
    lbHeadNumbers: TLabel;
    lbFloats: TLabel;
    cbFloats: TTHComboBox; // Ord(ShortFloats)
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    procedure Fill; override;
    procedure Apply; override;
  end;

implementation

uses
  uUtils;

{$R *.lfm}

resourcestring
  STR_TITLE = 'General';

class function TGeneralSettings.PageName: string;
begin
  Result := 'general';
end;

class function TGeneralSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TGeneralSettings.Group: TSettingsGroup;
begin
  Result := sgProgram;
end;

class function TGeneralSettings.Place: Integer;
begin
  Result := 10;
end;

procedure TGeneralSettings.Fill;
begin
  cbNewWindow.Checked := Options^.NewWindowAtStartup;
  cbMultiInst.Checked := DEF_FORCENEWINST;
  cbExplorerIntegration.Checked := Options^.ExplorerIntegration;
  cbMaximizeChildren.Checked := Options^.MaximizeNewChildren;
  cbSynchronizeDoTile.Checked := Options^.TileOnSynchronize;
  cbWheelZoom.Checked := Options^.ZoomOnWheel;
  cbNotify.Checked := Options^.NotifyOfDialogs;
  cbFloats.ItemIndex := Ord(Options^.ShortFloats);
end;

procedure TGeneralSettings.Apply;
begin
  Options^.NewWindowAtStartup := cbNewWindow.Checked;
  DEF_FORCENEWINST := cbMultiInst.Checked;
  Options^.ExplorerIntegration := cbExplorerIntegration.Checked;
  Options^.MaximizeNewChildren := cbMaximizeChildren.Checked;
  Options^.TileOnSynchronize := cbSynchronizeDoTile.Checked;
  Options^.ZoomOnWheel := cbWheelZoom.Checked;
  Options^.NotifyOfDialogs := cbNotify.Checked;
  Options^.ShortFloats := cbFloats.ItemIndex = 1;
end;

initialization
  RegisterSettingsPage(TGeneralSettings);

end.
