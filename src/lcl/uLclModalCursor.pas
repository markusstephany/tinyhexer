(*
  Tiny Hexer - normal mouse pointer in modal dialogs
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uLclModalCursor;

{ the vcl sets Screen.Cursor to crDefault while a modal dialog is shown and
  restores it afterwards, so a dialog of a running script (wait cursor) gets
  the normal pointer. the lcl keeps Screen.Cursor for the dialog. this unit
  does what the vcl does; it only needs to be in the uses clause. }

{$MODE DELPHI}

interface

implementation

uses
  Classes, Controls, Forms;

type
  TModalCursor = class
  private
    FSaved: array of TCursor;
  public
    procedure ModalBegin(Sender: TObject);
    procedure ModalEnd(Sender: TObject);
  end;

var
  ModalCursor: TModalCursor;

procedure TModalCursor.ModalBegin(Sender: TObject);
begin
  SetLength(FSaved, Length(FSaved) + 1);
  FSaved[High(FSaved)] := Screen.Cursor;
  Screen.Cursor := crDefault;
end;

procedure TModalCursor.ModalEnd(Sender: TObject);
begin
  if Length(FSaved) = 0 then
    Exit;
  Screen.Cursor := FSaved[High(FSaved)];
  SetLength(FSaved, Length(FSaved) - 1);
end;

initialization
  ModalCursor := TModalCursor.Create;
  Application.AddOnModalBeginHandler(ModalCursor.ModalBegin);
  Application.AddOnModalEndHandler(ModalCursor.ModalEnd);

finalization
  if Assigned(Application) then
  begin
    Application.RemoveOnModalBeginHandler(ModalCursor.ModalBegin);
    Application.RemoveOnModalEndHandler(ModalCursor.ModalEnd);
  end;
  ModalCursor.Free;

end.
