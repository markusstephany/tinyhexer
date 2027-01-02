(*
  Tiny Hexer - how a new editor looks before anything is set
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uEditorDefaults;

{$MODE DELPHI}

interface

uses
  THHexEditorEx;

{ for the editor windows and the example of the settings: what is not set is
  the same in both }
procedure SetEditorDefaults(Editor: TTHHexEditorEx);

implementation

uses
  THCharsets;

procedure SetEditorDefaults(Editor: TTHHexEditorEx);
begin
  Editor.Font.Name := 'Consolas';
  Editor.Font.Height := Editor.Scale96ToFont(-15);
  Editor.BytesPerRow := 16;
  Editor.Charset := csAnsi;
  Editor.OffsetFormat := '-!10:0x|';
  Editor.FocusFrame := True;
  Editor.DrawGridLines := True;
  Editor.InsertMode := True;
  Editor.HexLowerCase := True;
  Editor.DrawGutter3D := False;
  Editor.ShowRuler := True;
  Editor.ShowPositionIfNotFocused := True;
end;

end.
