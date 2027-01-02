(*
  Tiny Hexer - settings page: scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetScripts;

{$MODE DELPHI}

interface

uses
  Classes, Controls, StdCtrls, ComCtrls, THButtons, THFields, THLists, uGlobalOptions, uSettingsPages,
  uScriptFind;

type
  TScriptSettings = class(TGlobalPage)
    lbEvents: TLabel;
    lvEvents: TTHListView;
    lbEventsNote: TLabel;
    procedure lvEventsItemChecked(Sender: TObject; Item: TListItem);
    procedure lvEventsCustomDrawItem(Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  private
    FFound: TFoundScripts; // the rows of the list
    procedure FillEvents;
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    procedure Fill; override;
    procedure Applied; override;
  end;

implementation

uses
  SysUtils, uUtils, uStrings, uScript, uScriptEvents, uPermit, THThemeCore;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Scripts';
  STR_NO_EVENTS = 'No script in the scripts folder runs automatically on events or has a window (OPTION EVENT, OPTION WINDOW).';
  STR_ON_START = 'Tiny Hexer starts';
  STR_ON_END = 'Tiny Hexer ends';
  STR_ON_OPEN = 'a window is opened';
  STR_ON_SELECTION = 'the selection changes';
  STR_ON_CHANGE = 'the data change';
  STR_ON_THEME = 'the theme changes';
  STR_ON_ACTIVATE = 'Tiny Hexer comes to the front';
  STR_ON_SWITCH = 'another window becomes active';
  STR_ON_WINDOW = 'its own window is shown';

class function TScriptSettings.PageName: string;
begin
  Result := 'scripts';
end;

class function TScriptSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TScriptSettings.Group: TSettingsGroup;
begin
  Result := sgAutomation;
end;

class function TScriptSettings.Place: Integer;
begin
  Result := 10;
end;

procedure TScriptSettings.Fill;
begin
  FillEvents;
end;

procedure TScriptSettings.FillEvents;
const
  TEXTS: array[TScriptEvent] of string = (STR_ON_START, STR_ON_END, STR_ON_OPEN,
    STR_ON_SELECTION, STR_ON_CHANGE, STR_ON_THEME, STR_ON_ACTIVATE, STR_ON_SWITCH, STR_ON_WINDOW);
var
  F: TFoundScript;
  E: TScriptEvent;
  It: TListItem;
  S: string;
begin
  FFound := nil;
  lvEvents.Items.BeginUpdate;
  try
    lvEvents.Items.Clear;
    for F in FindScripts(['EVENT', 'WINDOW']) do
      if (F.Options.Events <> []) or (F.Problem <> '') then
      begin
        Insert(F, FFound, Length(FFound));
        S := '';
        for E in F.Options.Events do
        begin
          if S <> '' then
            S := S + ', ';
          S := S + TEXTS[E];
        end;
        if F.Problem <> '' then
          S := F.Problem;
        It := lvEvents.Items.Add;
        It.Caption := F.Options.Title;
        if It.Caption = '' then
          It.Caption := ChangeFileExt(ExtractFileName(F.FileName), '');
        It.SubItems.Add(F.FileName);
        It.SubItems.Add(S);
        It.Checked := (F.Problem = '') and (ScriptEvents <> nil) and ScriptEvents.Files.Has(F.FileName);
      end;
  finally
    lvEvents.Items.EndUpdate;
  end;
  lvEvents.Enabled := FFound <> nil;
  if FFound = nil then
    lbEventsNote.Caption := STR_NO_EVENTS;
end;

procedure TScriptSettings.lvEventsItemChecked(Sender: TObject; Item: TListItem);
begin
  if Item.Checked and (FFound[Item.Index].Problem <> '') then
    Item.Checked := False;
end;

procedure TScriptSettings.lvEventsCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if FFound[Item.Index].Problem <> '' then
    Sender.Canvas.Font.Color := THTheme.TextDisabled;
end;

// an ai tool cannot let a script run automatically on events
procedure TScriptSettings.Applied;
var
  Files: TScriptFiles;
  i: Integer;
begin
  if AiActive or (ScriptEvents = nil) then
    Exit;
  Files.Names := '';
  for i := 0 to High(FFound) do
    if lvEvents.Items[i].Checked then
      Files.Add(FFound[i].FileName);
  ScriptEvents.Files := Files;
  ScriptEvents.SaveSettings;
end;

initialization
  RegisterSettingsPage(TScriptSettings);

end.
