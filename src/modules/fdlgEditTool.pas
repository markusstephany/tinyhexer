(*
  Tiny Hexer - dialog: edit a tool
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgEditTool;

{$mode delphi}

interface

uses
  THButtons, THFields, uMTHForm, uModules, uToolsMenu, Windows, SysUtils, Classes,
  Graphics, Controls, Forms, ExtCtrls, StdCtrls;

type
  TdlgEditTool = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    Label1: TLabel;
    edCaption: TTHEdit;
    Label2: TLabel;
    edProgram: TTHEdit;
    Label3: TLabel;
    edDirectory: TTHEdit;
    Label4: TLabel;
    edArguments: TTHEdit;
    SpeedButton1: TTHButton;
    btnHelp: TTHButton;
    Label5: TLabel;
    edIcon: TTHEdit;
    SpeedButton2: TTHButton;
    PaintBox1: TPaintBox;
    procedure edCaptionChange(Sender: TObject);
    procedure SpeedButton1Click(Sender: TObject);
    procedure SpeedButton2Click(Sender: TObject);
    procedure edIconChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure PaintBox1Paint(Sender: TObject);
  private
    FHost: IModuleHost;
    FBMP: TBitmap;
  end;

// the dialog; False if it was cancelled
function EditTool(const Host: IModuleHost; var Tool: TTool): Boolean;

implementation

uses
  THScriptFiles, uUtils;

{$R *.lfm}

resourcestring
  STR_OPEN_TOOL_TITLE = 'Select application or document';


// the full name of a program found in the search path, else the name itself
function FindProgram(const Name: string): string;
begin
  if FileOrADSExists(Name) then
    Exit(ExpandFileName(Name));
  Result := ShellSearchFile(Name);
  if Result = '' then
    Result := Name;
end;

function EditTool(const Host: IModuleHost; var Tool: TTool): Boolean;
begin
  with TdlgEditTool.Create(Application) do
  try
    FHost := Host;
    edCaption.Text := Tool.Caption;
    edProgram.Text := Tool.FileName;
    edDirectory.Text := Tool.Folder;
    edArguments.Text := Tool.Params;
    edIcon.Text := Tool.Icon;
    Result := ShowModal = mrOK;
    if Result then
    begin
      Tool.Caption := edCaption.Text;
      Tool.FileName := FindProgram(edProgram.Text);
      Tool.Folder := edDirectory.Text;
      Tool.Params := edArguments.Text;
      Tool.Icon := edIcon.Text;
      if Tool.Caption = '' then
        Tool.Caption := ChangeFileExt(ExtractFileName(Tool.FileName), '');
      if Tool.Folder = '' then
        Tool.Folder := ExtractFilePath(Tool.FileName);
    end;
  finally
    Free;
  end;
end;

procedure TdlgEditTool.edCaptionChange(Sender: TObject);
begin
  btnOK.Enabled := edProgram.Text <> '';
end;

procedure TdlgEditTool.SpeedButton1Click(Sender: TObject);
var
  s: string;
begin
  if FHost.AskOpenName(STR_OPEN_TOOL_TITLE, '', s, edProgram.Text) then
  begin
    edProgram.Text := s;
    edCaption.Text := ChangeFileExt(ExtractFileName(s), '');
    edDirectory.Text := ExtractFilePath(s);
    if IsScriptFileName(s) then
      edArguments.Text := '$(SCRIPT)';
  end;
end;

procedure TdlgEditTool.SpeedButton2Click(Sender: TObject);
var
  fn: string;
  i: integer;
begin
  SplitIconName(edIcon.Text, fn, i);
  if fn = '' then
    fn := edProgram.Text;
  fn := FindProgram(fn);
  if not FileOrADSExists(fn) then
    fn := FindProgram('shell32.dll');
  if not FileOrADSExists(fn) then
    fn := ParamStr(0); // the program itself
  if ShellChangeIcon(fn, i) then
    edIcon.Text := fn+','+IntToStr(i);
end;

procedure TdlgEditTool.edIconChange(Sender: TObject);
begin
  if LoadFileIcon(edIcon.Text, FBMP) then
  begin
    FBMP.TransparentColor := FBMP.Canvas.Pixels[0, 0];
    FBMP.Transparent := True;
  end;
  PaintBox1.Invalidate;
end;

procedure TdlgEditTool.FormCreate(Sender: TObject);
begin
  FBMP := TBitmap.Create;
  FBMP.Width := 0;
  FBMP.Height := 0;
end;

procedure TdlgEditTool.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FBMP);
end;

procedure TdlgEditTool.PaintBox1Paint(Sender: TObject);
begin
  if Assigned(FBMP) then
    PaintBox1.Canvas.Draw(0,0,fBmp);
end;

end.
