(*
  Tiny Hexer - dialogs: settings of the program, of the editor, see
  uSettingsPages
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fdlgSettings;

{$MODE DELPHI}

interface

uses
  Classes, Controls, StdCtrls, ExtCtrls, THButtons, THPanels, uMTHForm, uSettingsPages;

type
  TdlgSettings = class(TMTHForm)
    lbNav: TTHNavList;
    pnRight: TPanel;
    pnTitle: TPanel;
    lbTitle: TLabel;
    pnPages: TPanel;
    pnFooter: TTHFooter;
    btnOK: TTHButton;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    procedure lbNavChange(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
  private
    FPages: TSettingsPages;
    FGroups: TSettingsGroups;
    procedure PageCreated(Page: TSettingsPage);
  protected
    procedure ShowFormHelp; override;
    procedure DoShow; override;
    procedure ThemeChanged; override;
  public
    constructor CreateFor(AOwner: TComponent; Groups: TSettingsGroups);
    // shows the page and the dialog, True: OK, the pages have applied their values
    function Edit(const Page: string): Boolean;
    property Pages: TSettingsPages read FPages;
  end;

// Page: '' the one shown last. True: OK, the pages have applied their values
function EditSettings(const Page: string = ''): Boolean;
// layout and colors as TEditorLookPage.Look says
function EditEditorSettings(const Page: string = ''): Boolean;

implementation

uses
  SysUtils, Forms, uUtils, uPersistence;

{$R *.lfm}

const
  SECTION = 'Settings dialog';
  KEY_PAGE = 'Page';
  KEY_EDITOR_PAGE = 'Editor page';

resourcestring
  STR_EDITOR = 'Editor settings';
  STR_NO_PAGE = 'There is no settings page "%s" (%s)';

function EditGroups(const Page, Key: string; Groups: TSettingsGroups): Boolean;
var
  D: TdlgSettings;
  S: string;
begin
  D := TdlgSettings.CreateFor(Application, Groups);
  try
    S := Page;
    if S = '' then
    begin
      S := LoadConfigString(nil, Key, '', SECTION);
      if not D.Pages.SelectPage(S) then
        S := '';
    end;
    Result := D.Edit(S);
    SaveConfigString(nil, Key, D.Pages.PageName, SECTION);
  finally
    D.Free;
  end;
end;

function EditSettings(const Page: string): Boolean;
begin
  Result := EditGroups(Page, KEY_PAGE, PROGRAM_SETTINGS);
end;

function EditEditorSettings(const Page: string): Boolean;
begin
  Result := EditGroups(Page, KEY_EDITOR_PAGE, EDITOR_SETTINGS);
end;

constructor TdlgSettings.CreateFor(AOwner: TComponent; Groups: TSettingsGroups);
begin
  inherited Create(AOwner);
  FGroups := Groups;
  if Groups = EDITOR_SETTINGS then
    Caption := STR_EDITOR;
  FPages := TSettingsPages.Create(Self, lbNav, pnPages, Groups);
  FPages.OnCreatePage := PageCreated;
end;

function TdlgSettings.Edit(const Page: string): Boolean;
begin
  if (Page <> '') and not FPages.SelectPage(Page) then
    raise Exception.CreateFmt(STR_NO_PAGE, [Page, SettingsPageNames(FGroups)]);
  lbNavChange(nil);
  Result := ShowModal = mrOK;
  if Result then
    FPages.Apply;
end;

procedure TdlgSettings.DoShow;
begin
  inherited DoShow;
  FPages.ThemeChanged;
end;

procedure TdlgSettings.ThemeChanged;
begin
  inherited ThemeChanged;
  if FPages <> nil then
    FPages.ThemeChanged;
end;

procedure TdlgSettings.PageCreated(Page: TSettingsPage);
begin
  ControlsAdded(Page);
end;

procedure TdlgSettings.lbNavChange(Sender: TObject);
begin
  if FPages = nil then // also changes while the form is loaded
    Exit;
  FPages.ShowPage;
  lbTitle.Caption := FPages.Title;
end;

procedure TdlgSettings.btnOKClick(Sender: TObject);
var
  Why: string;
begin
  if FPages.Check(Why) then
    ModalResult := mrOK
  else
    MsgDlg(mdError, Why, 0);
end;

procedure TdlgSettings.ShowFormHelp;
begin
  if FPages.HelpTopic <> '' then
    Help_Jump(FPages.HelpTopic)
  else
    inherited;
end;

end.
