(*
  Tiny Hexer - settings page: what scripts and ai tools may do
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  above the table of uPermitRules, below what is excepted from it
*)
unit fraSetPermissions;

{$mode delphi}

interface

uses
  THButtons, THFields, SysUtils, Classes, Controls, StdCtrls, ComCtrls, THLists,
  uCmdEffect, uPermitRules, uGlobalOptions, uSettingsPages;

type
  TExceptionKind = (exFolder, exServer, exScript);

  { an ai must not widen its own rights: while one acts, the page is not there
    and takes nothing over }
  TPermissionSettings = class(TGlobalPage)
    lbLevelOwn: TLabel;
    cbLevelOwn: TTHComboBox;
    lbLevelAi: TLabel;
    cbLevelAi: TTHComboBox;
    lvRules: TTHListView;
    lbSelected: TLabel;
    lbRowOwn: TLabel;
    cbRowOwn: TTHComboBox;
    lbRowAi: TLabel;
    cbRowAi: TTHComboBox;
    lbWarning: TLabel;
    lbExceptions: TLabel;
    lbSafeFolders: TLabel;
    lvExceptions: TTHListView;
    btnAddFolder: TTHButton;
    btnAddServer: TTHButton;
    btnAddScript: TTHButton;
    btnRemove: TTHButton;
    procedure cbLevelSelect(Sender: TObject);
    procedure cbRowSelect(Sender: TObject);
    procedure lvRulesSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvExceptionsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure btnAddFolderClick(Sender: TObject);
    procedure btnAddServerClick(Sender: TObject);
    procedure btnAddScriptClick(Sender: TObject);
    procedure btnRemoveClick(Sender: TObject);
  private
    FAnswers: array[TRuleActor] of TPermitAnswers;
    FFilling: Boolean;
    function LevelBox(Actor: TRuleActor): TTHComboBox;
    function RowBox(Actor: TRuleActor): TTHComboBox;
    // the row selected in the table
    function Row: TPermitRow;
    procedure ShowRules;
    procedure ShowRow;
    // folders are exceptions also from "Deny"
    procedure ShowSafeFolders;
    // one per line
    function GetExceptions(Kind: TExceptionKind): string;
    procedure AddExceptions(Kind: TExceptionKind; const Lines: string);
    procedure AddException(Kind: TExceptionKind; const Name: string);
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    class function Available: Boolean; override;
    procedure Fill; override;
    procedure Enter; override;
    procedure ThemeChanged; override;
    function Check(out Why: string): Boolean; override;
    procedure Apply; override;
  end;

implementation

uses
  Dialogs, THFileGate, THScriptFiles, THThemeCore, uPermit, uStrings, uUtils;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Permissions';
  STR_ONLY_USER = 'The permissions can be changed only by the user.';
  STR_READ_ONLY = 'Read only';
  STR_ASK = 'Ask';
  STR_STANDARD = 'Standard';
  STR_ALL = 'Allow everything';
  STR_CUSTOM = 'Custom';
  STR_ALLOW = 'Allow';
  STR_DENY = 'Deny';
  STR_FOLDER = 'AI tools read this folder without a question';
  STR_SERVER = 'AI tools may use this server';
  STR_SCRIPT = 'Script from outside, counts as an own one';
  STR_SELECT_FOLDER = 'Folder that AI tools may read without a question';
  STR_SELECT_SCRIPT = 'Script that counts as an own one';
  STR_ADD_SERVER = 'Add server';
  STR_SERVER_NAME = 'Name of the server, as in \\name\share:';
  STR_POWERFUL = 'With this, AI tools can do everything in the end, also change these settings.';
  STR_SAFE_FOLDERS = '"Read files" is denied to AI tools, but not in the folders listed here.';
  STR_MARKED = 'The file "%s" comes from the internet. Only scripts without this mark can count ' +
    'as own ones. Remove the mark? Do it only if you trust its source.';
  STR_NOT_REMOVED = 'The mark of the file "%s" cannot be removed.';

const
  LEVELS: array[TPermitLevel] of PResStringRec = (@STR_READ_ONLY, @STR_ASK, @STR_STANDARD,
    @STR_ALL, @STR_CUSTOM);
  ANSWERS: array[TPermitAnswer] of PResStringRec = (@STR_ALLOW, @STR_ASK, @STR_DENY);
  EXCEPTIONS: array[TExceptionKind] of PResStringRec = (@STR_FOLDER, @STR_SERVER, @STR_SCRIPT);

class function TPermissionSettings.PageName: string;
begin
  Result := 'permissions';
end;

class function TPermissionSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TPermissionSettings.Group: TSettingsGroup;
begin
  Result := sgAutomation;
end;

class function TPermissionSettings.Place: Integer;
begin
  Result := 30;
end;

class function TPermissionSettings.Available: Boolean;
begin
  Result := not AiActive;
end;

function TPermissionSettings.LevelBox(Actor: TRuleActor): TTHComboBox;
begin
  if Actor = raOwn then
    Result := cbLevelOwn
  else
    Result := cbLevelAi;
end;

function TPermissionSettings.RowBox(Actor: TRuleActor): TTHComboBox;
begin
  if Actor = raOwn then
    Result := cbRowOwn
  else
    Result := cbRowAi;
end;

function TPermissionSettings.Row: TPermitRow;
begin
  Result := Low(TPermitRow);
  if lvRules.ItemIndex > 0 then
    Result := TPermitRow(lvRules.ItemIndex);
end;

procedure TPermissionSettings.Fill;
var
  A: TRuleActor;
  L: TPermitLevel;
  N: TPermitAnswer;
  R: TPermitRow;
begin
  if AiActive then
    raise EPermitDenied.Create(STR_ONLY_USER);
  FFilling := True;
  try
    for A := Low(TRuleActor) to High(TRuleActor) do
    begin
      FAnswers[A] := PermitRulesOf(A, Options^.Permits.Rules[A]);
      LevelBox(A).Items.Clear;
      for L := Low(TPermitLevel) to High(TPermitLevel) do
        // the standard of ai tools is to ask
        if (A = raOwn) or (L <> plStandard) then
          LevelBox(A).Items.AddObject(LoadResString(LEVELS[L]), TObject(PtrInt(L)));
      RowBox(A).Items.Clear;
      for N := Low(TPermitAnswer) to High(TPermitAnswer) do
        RowBox(A).Items.Add(LoadResString(ANSWERS[N]));
    end;
    for R := Low(TPermitRow) to High(TPermitRow) do
      with lvRules.Items.Add do
      begin
        Caption := PermitRowTitle(R);
        SubItems.Add('');
        SubItems.Add('');
      end;
    AddExceptions(exFolder, Options^.Permits.Folders);
    AddExceptions(exServer, Options^.Permits.Servers);
    AddExceptions(exScript, Options^.Permits.Scripts);
  finally
    FFilling := False;
  end;
  ShowRules;
  btnRemove.Enabled := False;
end;

// the list loses its selection when windows makes it
procedure TPermissionSettings.Enter;
begin
  lvRules.HandleNeeded;
  if lvRules.ItemIndex < 0 then
    lvRules.ItemIndex := 0;
end;

procedure TPermissionSettings.ThemeChanged;
begin
  lbWarning.Font.Color := THTheme.WarnSymbol;
  lbSafeFolders.Font.Color := THTheme.WarnSymbol;
end;

procedure TPermissionSettings.ShowRules;
var
  A: TRuleActor;
  R: TPermitRow;
  Box: TTHComboBox;
  Powerful: Boolean;
begin
  Powerful := False;
  for R := Low(TPermitRow) to High(TPermitRow) do
  begin
    for A := Low(TRuleActor) to High(TRuleActor) do
      lvRules.Items[Ord(R)].SubItems[Ord(A)] := LoadResString(ANSWERS[FAnswers[A][R]]);
    Powerful := Powerful or ((R in POWERFUL_ROWS) and (FAnswers[raAi][R] = paAllow));
  end;
  for A := Low(TRuleActor) to High(TRuleActor) do
  begin
    Box := LevelBox(A);
    Box.ItemIndex := Box.Items.IndexOfObject(TObject(PtrInt(PermitLevelOf(A, FAnswers[A]))));
  end;
  if Powerful then
    lbWarning.Caption := WARNING_SIGN + STR_POWERFUL
  else
    lbWarning.Caption := '';
  ShowSafeFolders;
  ShowRow;
end;

procedure TPermissionSettings.ShowSafeFolders;
begin
  if (FAnswers[raAi][pwReadFiles] = paDeny) and (GetExceptions(exFolder) <> '') then
    lbSafeFolders.Caption := WARNING_SIGN + STR_SAFE_FOLDERS
  else
    lbSafeFolders.Caption := '';
end;

procedure TPermissionSettings.ShowRow;
var
  A: TRuleActor;
begin
  for A := Low(TRuleActor) to High(TRuleActor) do
    RowBox(A).ItemIndex := Ord(FAnswers[A][Row]);
end;

procedure TPermissionSettings.cbLevelSelect(Sender: TObject);
var
  A: TRuleActor;
  Box: TTHComboBox;
  L: TPermitLevel;
begin
  A := raOwn;
  if Sender = cbLevelAi then
    A := raAi;
  Box := LevelBox(A);
  if Box.ItemIndex < 0 then
    Exit;
  L := TPermitLevel(PtrInt(Box.Items.Objects[Box.ItemIndex]));
  // "custom" only shows that the rows were changed
  if L <> plCustom then
    FAnswers[A] := PermitLevelAnswers(A, L);
  ShowRules;
end;

procedure TPermissionSettings.cbRowSelect(Sender: TObject);
var
  A: TRuleActor;
begin
  A := raOwn;
  if Sender = cbRowAi then
    A := raAi;
  if RowBox(A).ItemIndex >= 0 then
    FAnswers[A][Row] := TPermitAnswer(RowBox(A).ItemIndex);
  ShowRules;
end;

procedure TPermissionSettings.lvRulesSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  if Selected and not FFilling then
    ShowRow;
end;

procedure TPermissionSettings.lvExceptionsSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  btnRemove.Enabled := lvExceptions.Selected <> nil;
end;

function TPermissionSettings.GetExceptions(Kind: TExceptionKind): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to lvExceptions.Items.Count - 1 do
    if lvExceptions.Items[i].Data = Pointer(PtrInt(Kind)) then
      Result := Result + lvExceptions.Items[i].Caption + LineEnding;
end;

procedure TPermissionSettings.AddExceptions(Kind: TExceptionKind; const Lines: string);
var
  S: string;
begin
  for S in Lines.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    AddException(Kind, S);
end;

procedure TPermissionSettings.AddException(Kind: TExceptionKind; const Name: string);
var
  i: Integer;
  Item: TListItem;
begin
  Item := nil;
  for i := 0 to lvExceptions.Items.Count - 1 do
    if (lvExceptions.Items[i].Data = Pointer(PtrInt(Kind))) and
      SameText(lvExceptions.Items[i].Caption, Name) then
      Item := lvExceptions.Items[i];
  if Item = nil then
  begin
    Item := lvExceptions.Items.Add;
    Item.Caption := Name;
    Item.SubItems.Add(LoadResString(EXCEPTIONS[Kind]));
    Item.Data := Pointer(PtrInt(Kind));
  end;
  if not FFilling then
  begin
    lvExceptions.Selected := Item;
    ShowSafeFolders;
  end;
end;

procedure TPermissionSettings.btnAddFolderClick(Sender: TObject);
var
  S: string;
begin
  S := '';
  if LSelectDirectory(STR_SELECT_FOLDER, S, S) and (S <> '') then
    AddException(exFolder, IncludeTrailingPathDelimiter(S));
end;

procedure TPermissionSettings.btnAddServerClick(Sender: TObject);
var
  S: string;
begin
  S := '';
  if not TextInputQuery(STR_ADD_SERVER, STR_SERVER_NAME, S) then
    Exit;
  // also a whole path
  S := Trim(S);
  if ServerOfPath(S) = '' then
    S := '\\' + S;
  S := ServerOfPath(S);
  if S <> '' then
    AddException(exServer, S);
end;

procedure TPermissionSettings.btnAddScriptClick(Sender: TObject);
var
  S: string;
begin
  S := '';
  if not Options^.OpenDialog(STR_SELECT_SCRIPT, STR_OPEN_SCRIPT_FILTER, S) or (S = '') then
    Exit;
  S := FullScriptPath(S);
  if HasMarkOfTheWeb(S) then
  begin
    if MsgDlg(mdWarningYN, Format(STR_MARKED, [S]), 0, mbNo) <> mrYes then
      Exit;
    if not GateDelete(S + ':Zone.Identifier') or HasMarkOfTheWeb(S) then
    begin
      MsgDlg(mdError, Format(STR_NOT_REMOVED, [S]), 0);
      Exit;
    end;
  end;
  AddException(exScript, S);
end;

procedure TPermissionSettings.btnRemoveClick(Sender: TObject);
begin
  if lvExceptions.Selected <> nil then
    lvExceptions.Selected.Delete;
  ShowSafeFolders;
  btnRemove.Enabled := lvExceptions.Selected <> nil;
end;

function TPermissionSettings.Check(out Why: string): Boolean;
begin
  Why := '';
  if AiActive then
    Why := STR_ONLY_USER;
  Result := Why = '';
end;

procedure TPermissionSettings.Apply;
var
  A: TRuleActor;
begin
  if AiActive then
    raise EPermitDenied.Create(STR_ONLY_USER);
  for A := Low(TRuleActor) to High(TRuleActor) do
    Options^.Permits.Rules[A] := PermitRulesText(A, FAnswers[A]);
  Options^.Permits.Folders := GetExceptions(exFolder);
  Options^.Permits.Servers := GetExceptions(exServer);
  Options^.Permits.Scripts := GetExceptions(exScript);
  SetPermitOptions(Options^.Permits);
end;

initialization
  RegisterSettingsPage(TPermissionSettings);

end.
