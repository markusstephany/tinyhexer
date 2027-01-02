(*
  Tiny Hexer - the tool window of a script (OPTION WINDOW)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the window docks like the others. what the script puts into it is in a form
  of its own inside, so the script can only change that one and it can be
  thrown away and made again.
*)
unit uScriptWindow;

{$mode delphi}

interface

uses
  Classes, uMTHForm, uScriptControls;

type
  TScriptWindow = class(TMTHForm)
  private
    FBody: TScriptForm;
    FOnShown, FOnGone: TNotifyEvent;
  protected
    procedure DoShow; override;
    procedure ShowFormHelp; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    // Name: also its key in the stored layout
    constructor CreateWindow(const AName, ACaption: string);
    destructor Destroy; override;
    // an empty one in place of the old one, not visible yet
    procedure NewBody;
    procedure ShowBody;
    procedure DropBody;
    property Body: TScriptForm read FBody; // nil: the script has not filled it
    property OnShown: TNotifyEvent read FOnShown write FOnShown;
    property OnGone: TNotifyEvent read FOnGone write FOnGone;
  end;

const
  // the name of the form inside for the script
  SCRIPT_WINDOW_ROOT = 'window';

implementation

uses
  Controls, Forms, Graphics, uUtils;

const
  HELP_PAGE = 'scr_directives';

constructor TScriptWindow.CreateWindow(const AName, ACaption: string);
begin
  CreateNew(Application);
  Name := AName;
  Caption := ACaption;
  BorderStyle := bsSizeToolWin;
  Position := poMainFormCenter;
  ScreenSnap := True;
  Color := clBtnFace;
  Font.Name := 'Segoe UI';
  Font.Height := -12;
  Font.Color := clWindowText;
  SetBounds(Left, Top, 336, 282);
  HelpType := htKeyword;
  HelpKeyword := HELP_PAGE;
end;

destructor TScriptWindow.Destroy;
begin
  if Assigned(FOnGone) then
    FOnGone(Self);
  inherited;
end;

procedure TScriptWindow.ShowFormHelp;
begin
  Help_Jump(HELP_PAGE);
end;

procedure TScriptWindow.DoShow;
begin
  inherited;
  if Assigned(FOnShown) then
    FOnShown(Self);
end;

procedure TScriptWindow.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FBody) then
    FBody := nil;
end;

procedure TScriptWindow.NewBody;
begin
  DropBody;
  FBody := TScriptForm.Create(Self);
  FBody.Name := SCRIPT_WINDOW_ROOT;
  FBody.Caption := Caption;
  FBody.BorderStyle := bsNone;
  FBody.Parent := Self;
  FBody.Align := alClient;
end;

procedure TScriptWindow.ShowBody;
begin
  if FBody <> nil then
    FBody.Visible := True;
end;

// later: a control in it may just have called the script
procedure TScriptWindow.DropBody;
var
  F: TScriptForm;
begin
  F := FBody;
  FBody := nil;
  if F = nil then
    Exit;
  F.Name := '';
  F.Visible := False;
  Application.ReleaseComponent(F);
end;

end.
