(*
  Tiny Hexer - editor windows as files of the scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the editor windows that scripts open as files (::current,
  ::editor, ::new, ::<window>): reading, writing, the size and the buffer.
  the host (Plugin_ReadFile ... in ffmTinyHexer1Main) finds the editor and
  checks the access mode of the file; here the protection of the window
  counts: an editor in read-only view takes neither data nor a new size.
  Ed = nil (no editor window) is an error of Sender.
*)
unit uPluginEditorFile;

{$MODE DELPHI}

interface

uses
  SysUtils, THHexEditor, uPlugins;

// reads from Position on, at most to the end of the data; moves Position
procedure EditorFileRead(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Position: Int64; var Buffer; const cSize: Cardinal; var cRead: Cardinal);
// writes at Position, the data grow behind the end; moves Position
procedure EditorFileWrite(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Position: Int64; const Buffer; const cSize: Cardinal; var cWritten: Cardinal);
// a new size; Position goes to the end
procedure EditorFileSetSize(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Position: Int64; const NewSize: Int64);
// the data of the editor in one piece (to read)
procedure EditorFileGetBuffer(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Buffer: Pointer; var Size: Int64);

var
  // a script is about to change the data of an editor
  OnEditorWrite: procedure(Ed: TCustomTHHexEditor) of object = nil;

implementation

uses
  uUtils, uStrings;

procedure CheckEditor(Sender: TCustomPlugin; Ed: TCustomTHHexEditor);
begin
  if not Assigned(Ed) then
    Sender.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
end;

// the protection of the window counts for scripts, too
procedure CheckWritable(Sender: TCustomPlugin; Ed: TCustomTHHexEditor);
begin
  CheckEditor(Sender, Ed);
  if Ed.ReadOnlyView then
    Sender.Error(STR_ERR_EDIT_READONLY, USER_ERROR_PRG_EDITOR);
  if Assigned(OnEditorWrite) then
    OnEditorWrite(Ed);
end;

procedure EditorFileRead(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Position: Int64; var Buffer; const cSize: Cardinal; var cRead: Cardinal);
begin
  CheckEditor(Sender, Ed);
  with Ed do
  begin
    if Position >= DataSize then
      cRead := 0
    else
    begin
      cRead := cSize;
      if (Position + cSize) > DataSize then
        cRead := DataSize - Position;
      ReadBuffer(Buffer, Position, cRead);
      Inc(Position, cRead);
    end;
  end;
end;

procedure EditorFileWrite(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Position: Int64; const Buffer; const cSize: Cardinal; var cWritten: Cardinal);
begin
  CheckWritable(Sender, Ed);
  with Ed do
  try
    cWritten := cSize;
    if (Position + cSize) > DataSize then
      DataSize := Position + cSize;
    WriteBuffer(Buffer, Position, cWritten);
    Inc(Position, cWritten);
  except
    cWritten := 0;
    raise;
  end;
end;

procedure EditorFileSetSize(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Position: Int64; const NewSize: Int64);
begin
  CheckWritable(Sender, Ed);
  if NewSize <> Ed.DataSize then
  begin
    Ed.DataSize := NewSize;
    // a write reports itself, a new size does not
    Ed.Changed;
  end;
  Position := Ed.DataSize;
end;

procedure EditorFileGetBuffer(Sender: TCustomPlugin; Ed: TCustomTHHexEditor;
  var Buffer: Pointer; var Size: Int64);
begin
  CheckEditor(Sender, Ed);
  Ed.PrepareForeignWrite;
  Buffer := Ed.GetFastPointer(0, Ed.DataSize);
  Size := Ed.DataSize;
end;

end.
