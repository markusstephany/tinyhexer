(*
  Tiny Hexer - module: find an open editor
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a tool window with the open editors; the list follows while typing and while editors are opened
  or closed (part of the name, * and ? as wildcards, or a regular expression)
*)

unit fdlgEditorFinder;

{$mode delphi}

interface

uses
  THFields, THLists, Classes, Controls, Forms, StdCtrls, ComCtrls, ExtCtrls,
  uModules, uMTHForm;

type
  TdlgEditorFinder = class(TMTHForm)
    edPattern: TTHEdit;
    cbRegex: TCheckBox;
    lblCount: TLabel;
    lvMatches: TTHListView;
    tmUpdate: TTimer;
    procedure FormShow(Sender: TObject);
    procedure FormHide(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure edPatternChange(Sender: TObject);
    procedure edPatternKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lvMatchesDblClick(Sender: TObject);
    procedure lvMatchesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure tmUpdateTimer(Sender: TObject);
  private
    FFiles: string; // the open editors at the last update, one per line
    FDirty: Boolean; // the filter has changed
    procedure UpdateList;
    procedure ActivateSelected;
  protected
    function StateName: string; override;
  public
    procedure LoadValues; override;
    procedure SaveValues; override;
    destructor Destroy; override;
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
  end;

  TEditorFinder = class(TModule)
  public
    class function Name: string; override;
    procedure Stop; override;
    procedure LoadSettings; override;
    procedure SaveSettings; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  SysUtils, StrUtils, Masks, RegExpr, LCLType, uCmdSpec, uPersistence;

{$R *.lfm}

const
  CMD_FINDEDITOR = 'EditFindEditor';
  SECTION = 'Find editor';

resourcestring
  STR_FINDEDITOR = 'Find editor';
  STR_FINDEDITOR_HINT = 'Show/hide the editor finder tool';
  STR_BADEXPRESSION = 'Invalid expression';
  STR_OPEN = '%d open';
  STR_OPEN_OF = '%d of %d';

var
  Host: IModuleHost = nil;
  dlgEditorFinder: TdlgEditorFinder = nil;

class function TdlgEditorFinder.IsMade: Boolean;
begin
  Result := Assigned(dlgEditorFinder);
end;

class procedure TdlgEditorFinder.GetWindow(var F: TForm);
begin
  if dlgEditorFinder = nil then
    dlgEditorFinder := TdlgEditorFinder.Create(Application);
  F := dlgEditorFinder;
end;

{ TEditorFinder }

class function TEditorFinder.Name: string;
begin
  Result := 'findeditor';
end;

procedure TEditorFinder.Stop;
begin
  Host := nil;
end;

procedure TEditorFinder.LoadSettings;
begin
  if TdlgEditorFinder.IsMade then
    dlgEditorFinder.LoadValues;
end;

procedure TEditorFinder.SaveSettings;
begin
  if TdlgEditorFinder.IsMade then
    dlgEditorFinder.SaveValues;
end;

procedure TEditorFinder.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
  Win: TToolWindow;
begin
  fdlgEditorFinder.Host := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_FINDEDITOR;
  Cmd.Caption := STR_FINDEDITOR;
  Cmd.Hint := STR_FINDEDITOR_HINT;
  Cmd.Beside := 'EditFindStore';
  Cmd.Place := mpBelow;
  Win := Default(TToolWindow);
  Win.Key := TdlgEditorFinder.ClassName;
  Win.Section := SECTION;
  Win.Shown := 'ToolVisible';
  Win.ValueSection := SECTION;
  Win.Values := 'Pattern Regex';
  Win.IsForm := TdlgEditorFinder.IsMade;
  Win.GetForm := TdlgEditorFinder.GetWindow;
  Host.AddWindow(Cmd, Win);
end;

{ TdlgEditorFinder }

destructor TdlgEditorFinder.Destroy;
begin
  inherited;
  if dlgEditorFinder = Self then
    dlgEditorFinder := nil;
end;

function TdlgEditorFinder.StateName: string;
begin
  Result := ClassName;
end;

procedure TdlgEditorFinder.LoadValues;
begin
  edPattern.Text := LoadConfigString(nil, 'Pattern', '', SECTION);
  cbRegex.Checked := LoadOptionInt(SECTION, 'Regex', 0) <> 0;
  FDirty := True;
end;

procedure TdlgEditorFinder.SaveValues;
begin
  SaveConfigString(nil, 'Pattern', edPattern.Text, SECTION);
  SaveOptionInt(SECTION, 'Regex', Ord(cbRegex.Checked));
end;

procedure TdlgEditorFinder.FormCreate(Sender: TObject);
begin
  // the list follows at the first tick
  LoadValues;
end;

procedure TdlgEditorFinder.FormShow(Sender: TObject);
begin
  tmUpdate.Interval := 150;
  tmUpdate.Enabled := True;
end;

procedure TdlgEditorFinder.FormHide(Sender: TObject);
begin
  tmUpdate.Enabled := False;
  SaveValues;
end;

procedure TdlgEditorFinder.edPatternChange(Sender: TObject);
begin
  // update shortly after the last key, not on every one
  FDirty := True;
  tmUpdate.Enabled := False;
  tmUpdate.Interval := 150;
  tmUpdate.Enabled := True;
end;

procedure TdlgEditorFinder.tmUpdateTimer(Sender: TObject);
var
  i: Integer;
  sFiles: string;
begin
  // after a change of the filter quickly, then once a second whether
  // editors were opened, closed or renamed
  tmUpdate.Interval := 1000;
  if (Host = nil) or not Visible then
  begin
    tmUpdate.Enabled := False;
    Exit;
  end;
  sFiles := '';
  for i := 0 to Host.EditorCount - 1 do
    sFiles := sFiles + Host.EditorName(i) + #10;
  if FDirty or (sFiles <> FFiles) then
  begin
    FFiles := sFiles;
    FDirty := False;
    UpdateList;
  end;
end;

procedure TdlgEditorFinder.UpdateList;
var
  Names: TStringList;
  Sel, sPattern: string;
  i, Total: Integer;
  RE: TRegExpr;
  Bad, Ok: Boolean;
begin
  Names := TStringList.Create;
  RE := nil;
  try
    Names.Text := FFiles;
    Total := Names.Count;
    sPattern := edPattern.Text;
    Bad := False;
    if cbRegex.Checked and (sPattern <> '') then
    begin
      RE := TRegExpr.Create;
      RE.ModifierI := True;
      try
        RE.Expression := sPattern;
        RE.Compile;
      except
        Bad := True;
      end;
    end;
    if Assigned(lvMatches.Selected) then
      Sel := lvMatches.Selected.Caption
    else
      Sel := '';
    lvMatches.Items.BeginUpdate;
    try
      lvMatches.Items.Clear;
      if not Bad then
        for i := 0 to Names.Count - 1 do
        begin
          if sPattern = '' then
            Ok := True
          else if Assigned(RE) then
          begin
            try
              Ok := RE.Exec(Names[i]);
            except
              Ok := False;
            end;
          end
          else if (Pos('?', sPattern) > 0) or (Pos('*', sPattern) > 0) then
            Ok := MatchesMask(Names[i], '*' + sPattern + '*')
          else
            Ok := AnsiContainsText(Names[i], sPattern);
          if Ok then
            with lvMatches.Items.Add do
            begin
              Caption := Names[i];
              Data := Pointer(PtrInt(i));
              if Caption = Sel then
                Selected := True;
            end;
        end;
      if (lvMatches.Selected = nil) and (lvMatches.Items.Count > 0) then
        lvMatches.Items[0].Selected := True;
    finally
      lvMatches.Items.EndUpdate;
    end;
    if Bad then
      lblCount.Caption := STR_BADEXPRESSION
    else if sPattern = '' then
      lblCount.Caption := Format(STR_OPEN, [Total])
    else
      lblCount.Caption := Format(STR_OPEN_OF, [lvMatches.Items.Count, Total]);
  finally
    RE.Free;
    Names.Free;
  end;
end;

procedure TdlgEditorFinder.ActivateSelected;
begin
  // the list may lag behind the last key and the editors
  tmUpdateTimer(nil);
  if lvMatches.Selected <> nil then
    Host.ActivateEditor(PtrInt(lvMatches.Selected.Data));
end;

procedure TdlgEditorFinder.edPatternKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  case Key of
    VK_RETURN:
      begin
        Key := 0;
        ActivateSelected;
      end;
    VK_DOWN:
      if lvMatches.Items.Count > 0 then
      begin
        Key := 0;
        lvMatches.SetFocus;
        if lvMatches.Selected = nil then
          lvMatches.Items[0].Selected := True;
      end;
  end;
end;

procedure TdlgEditorFinder.lvMatchesDblClick(Sender: TObject);
begin
  ActivateSelected;
end;

procedure TdlgEditorFinder.lvMatchesKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    ActivateSelected;
  end
  else if (Key = VK_UP) and Assigned(lvMatches.Selected) and
    (lvMatches.Selected.Index = 0) then
  begin
    // back into the filter, as from it with the down key
    Key := 0;
    edPattern.SetFocus;
  end;
end;

initialization
  CmdAddMenu(CMD_FINDEDITOR, 'edit', 'Shows or hides the editor finder.', 'ui');
  RegisterModule(TEditorFinder);

end.
