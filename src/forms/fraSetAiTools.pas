(*
  Tiny Hexer - settings page: the mcp server for ai tools
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fraSetAiTools;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, THLists, SysUtils, Classes, Controls, StdCtrls, ComCtrls,
  uGlobalOptions, uSettingsPages, uScriptTools;

type
  { an ai must not widen its own rights: while one acts, the page is not there
    and takes nothing over }
  TAiToolsSettings = class(TGlobalPage)
    cbEnabled: TCheckBox;
    lbPort: TLabel;
    edPort: TTHEdit;
    lbToken: TLabel;
    edToken: TTHEdit;
    btnNewKey: TTHButton;
    lbStatus: TLabel;
    lbConnect: TLabel;
    btnCopyCode: TTHButton;
    btnCopyDesktop: TTHButton;
    lbScripts: TLabel;
    lvScripts: TTHListView;
    lbScriptsNote: TLabel;
    procedure cbEnabledClick(Sender: TObject);
    procedure edPortChange(Sender: TObject);
    procedure btnNewKeyClick(Sender: TObject);
    procedure btnCopyCodeClick(Sender: TObject);
    procedure btnCopyDesktopClick(Sender: TObject);
    procedure lvScriptsItemChecked(Sender: TObject; Item: TListItem);
    procedure lvScriptsCustomDrawItem(Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  private
    FTools: TScriptTools; // the rows of the list
    procedure FillScripts;
    function GetPort: Word;
    procedure UpdateControls;
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    class function Help: string; override;
    class function Available: Boolean; override;
    procedure Fill; override;
    function Check(out Why: string): Boolean; override;
    procedure Applied; override;
  end;

// the command that adds tiny hexer to claude code
function McpClaudeCodeCommand(Port: Word; const Token: string): string;
// the entry for claude_desktop_config.json (the bridge thmcp.exe)
function McpClaudeDesktopEntry: string;

implementation

uses
  THClipGate, fpjson, uMcpServer, uPermit, uUtils, uToolSpec, THThemeCore;

{$R *.lfm}

resourcestring
  STR_TITLE = 'AI tools';
  STR_BAD_PORT = 'The port has to be a number from 1024 to 65535.';
  STR_NO_SCRIPTS = 'No script in the scripts folder is a tool for AI tools (OPTION TOOL).';
  STR_ONLY_USER = 'The settings of the AI tools can be changed only by the user.';

function McpClaudeCodeCommand(Port: Word; const Token: string): string;
begin
  Result := Format('claude mcp add --transport http tinyhexer ' +
    'http://127.0.0.1:%d%s --header "Authorization: Bearer %s"', [Port, MCP_PATH, Token]);
end;

function McpClaudeDesktopEntry: string;
var
  Exe: string;
begin
  Exe := StringToJSONString(ExtractFilePath(ParamStr(0)) + 'thmcp.exe');
  Result := '"tinyhexer": {' + LineEnding +
    '  "command": "' + Exe + '"' + LineEnding +
    '}';
end;

class function TAiToolsSettings.PageName: string;
begin
  Result := 'aitools';
end;

class function TAiToolsSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TAiToolsSettings.Group: TSettingsGroup;
begin
  Result := sgAutomation;
end;

class function TAiToolsSettings.Place: Integer;
begin
  Result := 20;
end;

class function TAiToolsSettings.Help: string;
begin
  Result := 'TdlgMcpServer';
end;

class function TAiToolsSettings.Available: Boolean;
begin
  Result := not AiActive;
end;

procedure TAiToolsSettings.Fill;
begin
  if AiActive then
    raise EPermitDenied.Create(STR_ONLY_USER);
  with Options^.Mcp do
  begin
    // first: the box makes a key if there is none
    edToken.Text := Token;
    edPort.Text := IntToStr(Port);
    cbEnabled.Checked := Enabled;
    lbStatus.Caption := Status;
  end;
  FillScripts;
  UpdateControls;
end;

procedure TAiToolsSettings.FillScripts;
var
  T: TScriptTool;
  It: TListItem;
begin
  FTools := FindScriptTools;
  lvScripts.Items.BeginUpdate;
  try
    lvScripts.Items.Clear;
    for T in FTools do
    begin
      It := lvScripts.Items.Add;
      It.Caption := USER_TOOL_PREFIX + T.Spec.Name;
      It.SubItems.Add(T.FileName);
      if T.Problem = '' then
        It.SubItems.Add(T.Spec.Text)
      else
        It.SubItems.Add(T.Problem);
      It.Checked := (T.Problem = '') and Options^.Mcp.Scripts.Has(T.FileName);
    end;
  finally
    lvScripts.Items.EndUpdate;
  end;
  lvScripts.Enabled := FTools <> nil;
  if FTools = nil then
    lbScriptsNote.Caption := STR_NO_SCRIPTS;
end;

procedure TAiToolsSettings.lvScriptsItemChecked(Sender: TObject; Item: TListItem);
begin
  if Item.Checked and (FTools[Item.Index].Problem <> '') then
    Item.Checked := False;
end;

procedure TAiToolsSettings.lvScriptsCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if FTools[Item.Index].Problem <> '' then
    Sender.Canvas.Font.Color := THTheme.TextDisabled;
end;

function TAiToolsSettings.Check(out Why: string): Boolean;
begin
  Why := '';
  if AiActive then
    Why := STR_ONLY_USER
  else if GetPort = 0 then
    Why := STR_BAD_PORT;
  Result := Why = '';
end;

// after all pages: starting the server can fail with a message
procedure TAiToolsSettings.Applied;
var
  M: TMcpOptions;
  i: Integer;
begin
  if AiActive then
    raise EPermitDenied.Create(STR_ONLY_USER);
  M := Options^.Mcp;
  M.Enabled := cbEnabled.Checked;
  M.Port := GetPort;
  M.Token := edToken.Text;
  M.Scripts.Names := '';
  for i := 0 to High(FTools) do
    if lvScripts.Items[i].Checked then
      M.Scripts.Add(FTools[i].FileName);
  Options^.TakeMcp(M);
end;

function TAiToolsSettings.GetPort: Word;
var
  n: Integer;
begin
  if TryStrToInt(edPort.Text, n) and (n >= 1024) and (n <= 65535) then
    Result := n
  else
    Result := 0;
end;

procedure TAiToolsSettings.UpdateControls;
begin
  btnCopyCode.Enabled := (GetPort <> 0) and (edToken.Text <> '');
end;

procedure TAiToolsSettings.cbEnabledClick(Sender: TObject);
begin
  if cbEnabled.Checked and (edToken.Text = '') then
    edToken.Text := McpNewToken;
  UpdateControls;
end;

procedure TAiToolsSettings.edPortChange(Sender: TObject);
begin
  UpdateControls;
end;

procedure TAiToolsSettings.btnNewKeyClick(Sender: TObject);
begin
  // tools connected so far need the new key (claude code: add again)
  edToken.Text := McpNewToken;
  UpdateControls;
end;

procedure TAiToolsSettings.btnCopyCodeClick(Sender: TObject);
begin
  SetClipText(McpClaudeCodeCommand(GetPort, edToken.Text));
end;

procedure TAiToolsSettings.btnCopyDesktopClick(Sender: TObject);
begin
  SetClipText(McpClaudeDesktopEntry);
end;

initialization
  RegisterSettingsPage(TAiToolsSettings);

end.
