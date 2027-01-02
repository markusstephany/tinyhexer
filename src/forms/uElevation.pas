(*
  Tiny Hexer - hint for missing administrator rights
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uElevation;

{ windows lets only elevated programs open drives and read the memory of most
  processes. without elevation the dialogs would stay empty, so they
  show a hint with a button that starts an elevated instance. }

{$MODE DELPHI}

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  ShellApi;

// true if the program runs with administrator rights (uac elevation)
function IsElevated: Boolean;

// starts a new instance with the same place for the settings; False if that failed
function StartInstance(const AArgs: string; const AVerb: string = ''): Boolean;
// starts a new elevated instance (windows asks for consent); false if the
// user declined or the start failed
function StartElevatedInstance: Boolean;

// puts a hint with the button "Start as administrator" above the controls of
// AForm and makes the form taller by the height of the hint
procedure AddElevationHint(AForm: TCustomForm; const AText: string);

implementation

uses
  uUtils, uStrings, THThemeApply, THPanels;

const
  TOKEN_ELEVATION_CLASS = 20; // TokenElevation of TOKEN_INFORMATION_CLASS
  BCM_SETSHIELD = $160C;

type
  THintButtonHandler = class(TComponent)
  public
    procedure Click(Sender: TObject);
  end;

  // the shield is a property of the window: set again for every new handle
  TShieldButton = class(TButton)
  protected
    procedure CreateWnd; override;
  end;

procedure TShieldButton.CreateWnd;
begin
  inherited CreateWnd;
  SendMessage(Handle, BCM_SETSHIELD, 0, 1);
end;

function IsElevated: Boolean;
var
  hToken: THandle;
  Elevation, Len: DWORD;
begin
  Result := False;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, hToken) then
    Exit;
  try
    Elevation := 0;
    Len := 0;
    if GetTokenInformation(hToken, TTokenInformationClass(TOKEN_ELEVATION_CLASS),
      @Elevation, SizeOf(Elevation), Len) then
      Result := Elevation <> 0;
  finally
    CloseHandle(hToken);
  end;
end;

function StartInstance(const AArgs, AVerb: string): Boolean;
var
  Params: string;
begin
  Params := '/NEWINST';
  if DEF_U3 then
    Params := Params + ' /U3';
  if DEF_FORCENOSETTINGS then
    Params := Params + ' /NOSETTINGS';
  Result := ShellOpen(ParamStr(0), TrimRight(Params + ' ' + AArgs), AVerb);
end;

function StartElevatedInstance: Boolean;
begin
  Result := StartInstance('', 'runas');
end;

procedure THintButtonHandler.Click(Sender: TObject);
var
  F: TCustomForm;
begin
  if StartElevatedInstance then
  begin
    F := GetParentForm(TControl(Sender));
    if Assigned(F) then
      F.ModalResult := mrCancel;
  end;
end;

procedure AddElevationHint(AForm: TCustomForm; const AText: string);
const
  MARGIN = 8;
var
  Bar: TTHInfoBar;
  Btn: TShieldButton;
  Bmp: TBitmap;
  i, H, BtnW, BtnH: Integer;
  C: TControl;
  List: TList;
  Content: TPanel;
begin
  // a dialog that fills itself again (Reload) asks a second time
  if AForm.FindComponent('pnElevationHint') <> nil then
    Exit;
  List := TList.Create;
  try
    for i := 0 to Pred(AForm.ControlCount) do
      List.Add(AForm.Controls[i]);

    // the warning bar of the design: it paints itself in the colours of the
    // design shown, also after a switch; the button stands on its right
    Bar := TTHInfoBar.Create(AForm);
    Bar.Name := 'pnElevationHint';
    Bar.AutoSize := False;
    Bar.Kind := ikWarning;
    Bar.Caption := AText;
    Bar.Parent := AForm;
    Bar.Width := AForm.ClientWidth;

    Btn := TShieldButton.Create(AForm);
    Btn.Name := 'btnStartAsAdmin';
    Btn.Caption := STR_START_AS_ADMIN;
    Btn.Parent := Bar;
    Btn.OnClick := THintButtonHandler.Create(Btn).Click;
    // measure with the font the controls really use
    Bmp := TBitmap.Create;
    try
      Bmp.Canvas.Font.Assign(Bar.Font);
      BtnW := Bmp.Canvas.TextWidth(STR_START_AS_ADMIN) + 48;
      BtnH := Bmp.Canvas.TextHeight('Wg') + 12;
    finally
      Bmp.Free;
    end;
    // the wrapped text left of the button, MARGIN apart
    Bar.ActionWidth := BtnW + MARGIN;
    H := Bar.NeededHeight(AForm.ClientWidth);
    if H < BtnH + 2 * MARGIN then
      H := BtnH + 2 * MARGIN;

    // the controls move unchanged into a panel of the old client size, the
    // hint goes above it: so the anchors of the controls keep their meaning
    Content := TPanel.Create(AForm);
    Content.Name := 'pnElevationContent';
    Content.Caption := '';
    Content.BevelOuter := bvNone;
    Content.BorderWidth := AForm.BorderWidth;
    Content.SetBounds(0, 0, AForm.ClientWidth, AForm.ClientHeight);
    Content.Parent := AForm;
    for i := 0 to Pred(List.Count) do
      TControl(List[i]).Parent := Content;
    AForm.BorderWidth := 0;
    if AForm.Constraints.MinHeight > 0 then
      AForm.Constraints.MinHeight := AForm.Constraints.MinHeight + H;
    AForm.ClientHeight := Content.Height + H;
    Bar.Height := H;
    Bar.Align := alTop;
    Content.Align := alClient;
    Content.TabOrder := 0;
    Btn.SetBounds(Bar.Width - BtnW - MARGIN, (H - BtnH) div 2, BtnW, BtnH);
    Btn.Anchors := [akTop, akRight];
  finally
    List.Free;
  end;
  // the moved controls have new windows: the dark design again
  if AForm.HandleAllocated and AForm.Visible then
    ApplyWindowTheme(AForm);
end;

end.
