(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the file interface of scripts (uPlugins, TCustomPlugin): files
  on disk with their access modes and write protection, the special files
  (::current ...) through the handlers of the host, and the editor windows as
  files (uPluginEditorFile, as Plugin_ReadFile/WriteFile/SetFileSize/
  GetFileBuffer of the main window use it): an editor in read-only view takes
  neither data nor a new size. the editor lies on a form that is
  never shown }
unit tcPluginFiles;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Windows, fpcunit, testregistry, uUtils, uStrings,
  uExpression, uPlugins, uScript, uPluginEditorFile, THHexEditor, THHexEditorEx;

type
  { a script object with the host of the main window in small: every special file is
    the editor Editor (nil: no editor window) }
  TFilePlugin = class(TCustomPlugin)
  private
    procedure HostOpen(Sender: TCustomPlugin; const FName: string; const Disp:
      TPluginFileModes; var Handle: THandle);
    procedure HostClose(Sender: TCustomPlugin; const Handle: THandle);
    procedure HostRead(Sender: TCustomPlugin; const Handle: THandle;
      var Buffer; const cSize: Cardinal; var cRead: Cardinal);
    procedure HostWrite(Sender: TCustomPlugin; const Handle: THandle;
      const Buffer; const cSize: Cardinal; var cWritten: Cardinal);
    procedure HostSeek(Sender: TCustomPlugin; const Handle: THandle; const
      Offset: Int64; const View: Integer; var Position: Int64);
    procedure HostSetSize(Sender: TCustomPlugin; const Handle: THandle; const
      NewSize: Int64);
    procedure HostGetBuffer(Sender: TCustomPlugin; const Handle: THandle;
      var Buffer: Pointer; var Size: Int64);
  protected
    procedure DoProcessMessages; override;
  public
    Editor: TCustomTHHexEditor;
    Position: Int64;
    Opened: string;
    Closed: Integer;
    procedure UseHost;
    function Open(const Name, Access: string): Integer;
    function Write(F: Integer; const S: RawByteString): Cardinal;
    procedure WriteAll(F: Integer; const S: RawByteString);
    function Read(F: Integer; Count: Cardinal): RawByteString;
    procedure Close(F: Integer);
    procedure SetSize(F: Integer; NewSize: Int64);
    procedure SetProp(F: Integer; const Name: string; Value: Int64);
    function Seek(F: Integer; Offset: Int64): Int64;
    procedure GetBuffer(F: Integer; var Buffer: Pointer; var Size: Int64);
    function Modes(const Access: string): TPluginFileModes;
  end;

  TTestPluginFiles = class(TTestCase)
  private
    FFile: string;
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    FPlugin: TFilePlugin;
    FChanges: Integer;
    procedure EditorChanged(Sender: TObject);
    function Content: RawByteString;
    procedure CheckError(const What: string; E: Exception; Number: Integer;
      const Msg: string = '');
    procedure CheckSizeRefused(const What: string; F: Integer; NewSize: Int64;
      AsProperty: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FileModes;
    procedure FileReadOnlyOpen;
    procedure FileSizePropertyReadOnly;
    procedure FileNegativeSize;
    procedure FileCreateTruncates;
    procedure FileReadWriteKeeps;
    procedure FileWriteProtected;
    procedure FileMissing;
    procedure FileNoBuffer;
    procedure FileClosed;
    procedure SpecialWithoutHost;
    procedure EditorReadWrite;
    procedure EditorGrows;
    procedure EditorSizeReported;
    procedure EditorBuffer;
    procedure EditorReadOnlyNoWrite;
    procedure EditorReadOnlyNoSize;
    procedure EditorReadOnlyReads;
    procedure EditorFixedSize;
    procedure NoEditor;
  end;

  // the files a script leaves open
  TTestScriptEndFiles = class(TTestCase)
  private
    FDir: string;
    function FileText(const Name: string): string;
    procedure WriteText(const Name, S: string);
    // False while somebody still has the file open
    function IsFree(const Name: string): Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ErrorClosesTheOthers;
    procedure EventFileClosedAtNextRun;
  end;

implementation

const
  DATA = 'abcdef';

var
  FileCounter: Integer = 0;

function TempName: string;
begin
  Inc(FileCounter);
  Result := Format('%sth_plgfile_%d_%d.bin', [IncludeTrailingPathDelimiter(GetTempDir),
    GetCurrentProcessId, FileCounter]);
end;

procedure WriteBytes(const AName: string; const S: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmCreate);
  try
    if S <> '' then
      F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function ReadBytes(const AName: string): RawByteString;
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ TFilePlugin }

procedure TFilePlugin.DoProcessMessages;
begin
end;

procedure TFilePlugin.UseHost;
begin
  OnOpenFile := HostOpen;
  OnCloseFile := HostClose;
  OnReadFile := HostRead;
  OnWriteFile := HostWrite;
  OnSeekFile := HostSeek;
  OnSetFileSize := HostSetSize;
  OnGetFileBuffer := HostGetBuffer;
end;

procedure TFilePlugin.HostOpen(Sender: TCustomPlugin; const FName: string;
  const Disp: TPluginFileModes; var Handle: THandle);
begin
  Opened := FName;
  Position := 0;
  Handle := 7;
end;

procedure TFilePlugin.HostClose(Sender: TCustomPlugin; const Handle: THandle);
begin
  Inc(Closed);
end;

procedure TFilePlugin.HostRead(Sender: TCustomPlugin; const Handle: THandle;
  var Buffer; const cSize: Cardinal; var cRead: Cardinal);
begin
  EditorFileRead(Sender, Editor, Position, Buffer, cSize, cRead);
end;

procedure TFilePlugin.HostWrite(Sender: TCustomPlugin; const Handle: THandle;
  const Buffer; const cSize: Cardinal; var cWritten: Cardinal);
begin
  EditorFileWrite(Sender, Editor, Position, Buffer, cSize, cWritten);
end;

procedure TFilePlugin.HostSeek(Sender: TCustomPlugin; const Handle: THandle;
  const Offset: Int64; const View: Integer; var Position: Int64);
begin
  Self.Position := Offset;
  Position := Offset;
end;

procedure TFilePlugin.HostSetSize(Sender: TCustomPlugin; const Handle: THandle;
  const NewSize: Int64);
begin
  EditorFileSetSize(Sender, Editor, Position, NewSize);
end;

procedure TFilePlugin.HostGetBuffer(Sender: TCustomPlugin; const Handle: THandle;
  var Buffer: Pointer; var Size: Int64);
begin
  EditorFileGetBuffer(Sender, Editor, Buffer, Size);
end;

function TFilePlugin.Open(const Name, Access: string): Integer;
begin
  Result := DoOpenFile(Name, GetFileDisposition(Access));
end;

function TFilePlugin.Write(F: Integer; const S: RawByteString): Cardinal;
begin
  Result := DoWriteFileBuffer(F, S[1], Length(S));
end;

procedure TFilePlugin.WriteAll(F: Integer; const S: RawByteString);
begin
  CheckWrite(F, S[1], Length(S));
end;

function TFilePlugin.Read(F: Integer; Count: Cardinal): RawByteString;
begin
  SetLength(Result, Count);
  if Count > 0 then
    SetLength(Result, DoReadFileBuffer(F, Result[1], Count));
end;

procedure TFilePlugin.Close(F: Integer);
begin
  DoCloseFile(F);
end;

procedure TFilePlugin.SetSize(F: Integer; NewSize: Int64);
begin
  DoSetFileSize(F, NewSize);
end;

{ the way of FILESETPROP and of the property callbacks of the DLLs }
procedure TFilePlugin.SetProp(F: Integer; const Name: string; Value: Int64);
var
  V: TPluginVar;
begin
  V := Default(TPluginVar);
  V.Kind := vkSigQWord;
  V.SQ_Value := Value;
  DoSetFileProperty(F, Name, V);
end;

function TFilePlugin.Seek(F: Integer; Offset: Int64): Int64;
begin
  Result := DoSeekFile(F, Offset, FILE_BEGIN);
end;

procedure TFilePlugin.GetBuffer(F: Integer; var Buffer: Pointer; var Size: Int64);
begin
  DoGetFileBuffer(F, Buffer, Size);
end;

function TFilePlugin.Modes(const Access: string): TPluginFileModes;
begin
  Result := GetFileDisposition(Access);
end;

{ TTestPluginFiles }

procedure TTestPluginFiles.SetUp;
var
  m: TStringStream;
begin
  FFile := TempName;
  WriteBytes(FFile, DATA);
  // the editor needs a parent window; the form is never shown
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  m := TStringStream.Create(DATA);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
  FPlugin := TFilePlugin.Create;
  FPlugin.Editor := FEditor;
end;

procedure TTestPluginFiles.TearDown;
begin
  FreeAndNil(FPlugin);
  FEditor := nil;
  FreeAndNil(FForm);
  if FileExists(FFile) then
  begin
    FileSetAttr(FFile, faArchive);
    SysUtils.DeleteFile(FFile);
  end;
end;

function TTestPluginFiles.Content: RawByteString;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestPluginFiles.CheckError(const What: string; E: Exception;
  Number: Integer; const Msg: string);
begin
  AssertTrue(What + ': plugin error, not ' + E.ClassName, E is EPlugin);
  AssertEquals(What + ': number', Number, EPlugin(E).ErrorNumber);
  if Msg <> '' then
    AssertEquals(What + ': message', Msg, E.Message);
end;

procedure TTestPluginFiles.FileModes;
begin
  AssertTrue('empty reads', FPlugin.Modes('') = [pfmRead]);
  AssertTrue('r', FPlugin.Modes('r') = [pfmRead]);
  AssertTrue('rw', FPlugin.Modes('rW') = [pfmRead, pfmWrite]);
  AssertTrue('c', FPlugin.Modes('C') = [pfmCreate]);
  try
    FPlugin.Modes('rx');
    Fail('unknown mode taken');
  except
    on E: EPlugin do
      CheckError('rx', E, PLUGIN_ERROR_FILEMODE);
  end;
end;

{ a new size of a file on disk must give the script error with the file name }
procedure TTestPluginFiles.CheckSizeRefused(const What: string; F: Integer;
  NewSize: Int64; AsProperty: Boolean);
begin
  try
    if AsProperty then
      FPlugin.SetProp(F, 'size', NewSize)
    else
      FPlugin.SetSize(F, NewSize);
    Fail(What + ': size taken');
  except
    on E: EPlugin do
    begin
      CheckError(What, E, PLUGIN_ERROR_FILE_CANNOT_WRITE);
      AssertTrue(What + ': file name', Pos(ExtractFileName(FFile), E.Message) > 0);
    end;
  end;
end;

{ opened to read: writing gives nothing and changes nothing, CheckWrite (the
  script commands) makes an error of it }
procedure TTestPluginFiles.FileReadOnlyOpen;
var
  F: Integer;
begin
  F := FPlugin.Open(FFile, 'r');
  AssertEquals('read', 'abc', FPlugin.Read(F, 3));
  AssertEquals('nothing written', 0, FPlugin.Write(F, 'XY'));
  try
    FPlugin.WriteAll(F, 'XY');
    Fail('no error');
  except
    on E: EPlugin do
      CheckError('write', E, PLUGIN_ERROR_FILE_CANNOT_WRITE);
  end;
  CheckSizeRefused('size', F, 1, False);
  FPlugin.Close(F);
  AssertEquals('file unchanged', DATA, ReadBytes(FFile));
end;

procedure TTestPluginFiles.FileSizePropertyReadOnly;
var
  F: Integer;
begin
  F := FPlugin.Open(FFile, 'r');
  CheckSizeRefused('size property', F, 1, True);
  FPlugin.Close(F);
  AssertEquals('file unchanged', DATA, ReadBytes(FFile));
end;

{ -1 must not reach FileTruncate, it would cut the file at the position }
procedure TTestPluginFiles.FileNegativeSize;
var
  F: Integer;
begin
  F := FPlugin.Open(FFile, 'rw');
  AssertEquals('position away from the start', 'ab', FPlugin.Read(F, 2));
  CheckSizeRefused('-1', F, -1, False);
  CheckSizeRefused('-1 as property', F, -1, True);
  CheckSizeRefused('-2', F, -2, False);
  FPlugin.Close(F);
  AssertEquals('file unchanged', DATA, ReadBytes(FFile));
end;

procedure TTestPluginFiles.FileCreateTruncates;
var
  F: Integer;
begin
  F := FPlugin.Open(FFile, 'c');
  AssertEquals('empty', 0, uUtils.GetFileSize(FFile));
  AssertEquals('written', 2, FPlugin.Write(F, 'xy'));
  FPlugin.Close(F);
  AssertEquals('new content', 'xy', ReadBytes(FFile));
  // a new file is made
  SysUtils.DeleteFile(FFile);
  F := FPlugin.Open(FFile, 'c');
  FPlugin.WriteAll(F, 'n');
  FPlugin.Close(F);
  AssertEquals('created', 'n', ReadBytes(FFile));
end;

procedure TTestPluginFiles.FileReadWriteKeeps;
var
  F: Integer;
begin
  F := FPlugin.Open(FFile, 'rw');
  AssertEquals('kept', 'ab', FPlugin.Read(F, 2));
  FPlugin.Seek(F, 1);
  FPlugin.WriteAll(F, 'XY');
  FPlugin.SetSize(F, 5);
  FPlugin.Close(F);
  AssertEquals('changed in place', 'aXYde', ReadBytes(FFile));
end;

{ the read-only attribute: not opened to write, nothing open afterwards }
procedure TTestPluginFiles.FileWriteProtected;
begin
  AssertEquals('attribute set', 0, FileSetAttr(FFile, faReadOnly));
  try
    FPlugin.Open(FFile, 'w');
    Fail('opened to write');
  except
    on E: EPlugin do
      CheckError('open w', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  try
    FPlugin.Open(FFile, 'c');
    Fail('opened to create');
  except
    on E: EPlugin do
      CheckError('open c', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  try
    FPlugin.Write(0, 'X');
    Fail('a file is open');
  except
    on E: EPlugin do
      CheckError('no file', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  AssertEquals('reading still works', 0, FPlugin.Open(FFile, 'r'));
  AssertEquals('file unchanged', DATA, ReadBytes(FFile));
end;

procedure TTestPluginFiles.FileMissing;
begin
  try
    FPlugin.Open(FFile + '.none', 'r');
    Fail('opened');
  except
    on E: EPlugin do
      CheckError('open', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  try
    FPlugin.Open(FFile + '.none', 'w');
    Fail('opened to write');
  except
    on E: EPlugin do
      CheckError('open w', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  AssertFalse('not created', FileExists(FFile + '.none'));
end;

{ a file on disk has no buffer in memory }
procedure TTestPluginFiles.FileNoBuffer;
var
  F: Integer;
  P: Pointer;
  Size: Int64;
begin
  F := FPlugin.Open(FFile, 'r');
  P := nil;
  Size := -1;
  try
    FPlugin.GetBuffer(F, P, Size);
    Fail('buffer of a file');
  except
    on E: EPlugin do
      CheckError('buffer', E, PLUGIN_ERROR_TYPE);
  end;
end;

procedure TTestPluginFiles.FileClosed;
var
  F: Integer;
begin
  F := FPlugin.Open(FFile, 'rw');
  FPlugin.Close(F);
  try
    FPlugin.Write(F, 'X');
    Fail('written to a closed file');
  except
    on E: EPlugin do
      CheckError('write', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  try
    FPlugin.Close(F);
    Fail('closed twice');
  except
    on E: EPlugin do
      CheckError('close', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  try
    FPlugin.Read(F + 1, 1);
    Fail('read from a file never opened');
  except
    on E: EPlugin do
      CheckError('read', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  AssertEquals('file unchanged', DATA, ReadBytes(FFile));
end;

{ a special file needs the host; without it, it cannot be opened }
procedure TTestPluginFiles.SpecialWithoutHost;
begin
  try
    FPlugin.Open('::current', 'rw');
    Fail('opened without a host');
  except
    on E: EPlugin do
      CheckError('open', E, PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
  AssertEquals('editor unchanged', DATA, Content);
end;

procedure TTestPluginFiles.EditorReadWrite;
var
  F: Integer;
begin
  FPlugin.UseHost;
  F := FPlugin.Open('::current', 'rw');
  AssertEquals('to the host', '::current', FPlugin.Opened);
  AssertEquals('read', 'abc', FPlugin.Read(F, 3));
  AssertEquals('position', 3, FPlugin.Position);
  AssertEquals('written', 2, FPlugin.Write(F, 'XY'));
  AssertEquals('in the editor', 'abcXYf', Content);
  AssertEquals('read up to the end', 'f', FPlugin.Read(F, 10));
  AssertEquals('nothing behind the end', '', FPlugin.Read(F, 10));
  FPlugin.Close(F);
  AssertEquals('closed by the host', 1, FPlugin.Closed);
end;

{ writing behind the end makes the data larger, a new size cuts them }
procedure TTestPluginFiles.EditorChanged(Sender: TObject);
begin
  Inc(FChanges);
end;

{ status bar, value editor and ChangeVersion depend on it }
procedure TTestPluginFiles.EditorSizeReported;
var
  F: Integer;
begin
  FPlugin.UseHost;
  F := FPlugin.Open('::current', 'rw');
  FEditor.OnChange := EditorChanged;
  FChanges := 0;
  FPlugin.SetSize(F, 3);
  AssertEquals('new size', 1, FChanges);
  FPlugin.SetSize(F, 3);
  AssertEquals('same size', 1, FChanges);
  FPlugin.Close(F);
end;

procedure TTestPluginFiles.EditorGrows;
var
  F: Integer;
begin
  FPlugin.UseHost;
  F := FPlugin.Open('::current', 'rw');
  FPlugin.Seek(F, 4);
  FPlugin.WriteAll(F, 'WXYZ');
  AssertEquals('grown', 'abcdWXYZ', Content);
  FPlugin.SetSize(F, 3);
  AssertEquals('cut', 'abc', Content);
  AssertEquals('position at the end', 3, FPlugin.Position);
end;

procedure TTestPluginFiles.EditorBuffer;
var
  F: Integer;
  P: Pointer;
  Size: Int64;
  S: RawByteString;
begin
  FPlugin.UseHost;
  F := FPlugin.Open('::current', 'r');
  P := nil;
  Size := 0;
  FPlugin.GetBuffer(F, P, Size);
  AssertEquals('size', Length(DATA), Size);
  SetString(S, PAnsiChar(P), Size);
  AssertEquals('data', DATA, S);
end;

{ read-only view: no data from scripts, the editor keeps its own }
procedure TTestPluginFiles.EditorReadOnlyNoWrite;
var
  F: Integer;
begin
  FPlugin.UseHost;
  FEditor.ReadOnlyView := True;
  F := FPlugin.Open('::current', 'rw');
  try
    FPlugin.Write(F, 'XY');
    Fail('written in read-only view');
  except
    on E: Exception do
      CheckError('write', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_READONLY);
  end;
  AssertEquals('position kept', 0, FPlugin.Position);
  AssertEquals('editor unchanged', DATA, Content);
  FEditor.ReadOnlyView := False;
  FPlugin.WriteAll(F, 'XY');
  AssertEquals('written after the view is off', 'XYcdef', Content);
end;

{ also no new size (the size property and filesetsize of scripts) }
procedure TTestPluginFiles.EditorReadOnlyNoSize;
var
  F: Integer;
begin
  FPlugin.UseHost;
  FEditor.ReadOnlyView := True;
  F := FPlugin.Open('::current', 'rw');
  try
    FPlugin.SetSize(F, 2);
    Fail('size changed in read-only view');
  except
    on E: Exception do
      CheckError('cut', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_READONLY);
  end;
  try
    FPlugin.SetSize(F, 20);
    Fail('size changed in read-only view');
  except
    on E: Exception do
      CheckError('grow', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_READONLY);
  end;
  AssertEquals('editor unchanged', DATA, Content);
end;

{ reading stays possible; the buffer is given out to read (FILEWRITE f e of
  scripts copies a file with it) }
procedure TTestPluginFiles.EditorReadOnlyReads;
var
  F: Integer;
  P: Pointer;
  Size: Int64;
begin
  FPlugin.UseHost;
  FEditor.ReadOnlyView := True;
  F := FPlugin.Open('::current', 'r');
  AssertEquals('read', 'abcd', FPlugin.Read(F, 4));
  P := nil;
  Size := 0;
  FPlugin.GetBuffer(F, P, Size);
  AssertEquals('size', Length(DATA), Size);
  AssertTrue('buffer', P <> nil);
end;

{ a fixed size (drives, processes): written in place, the editor itself refuses
  to grow }
procedure TTestPluginFiles.EditorFixedSize;
var
  F: Integer;
  Refused: Boolean;
begin
  FPlugin.UseHost;
  FEditor.NoSizeChange := True;
  F := FPlugin.Open('::current', 'rw');
  FPlugin.Seek(F, 4);
  AssertEquals('in place', 2, FPlugin.Write(F, 'XY'));
  AssertEquals('written', 'abcdXY', Content);
  Refused := False;
  try
    FPlugin.Write(F, 'Z');
  except
    on E: ETHHexEditor do
      Refused := True;
  end;
  AssertTrue('fixed size not grown', Refused);
  AssertEquals('size kept', 'abcdXY', Content);
  AssertEquals('position kept', 6, FPlugin.Position);
end;

{ no editor window (::current without a window): every access is an error }
procedure TTestPluginFiles.NoEditor;
var
  F: Integer;
  P: Pointer;
  Size: Int64;
begin
  FPlugin.UseHost;
  FPlugin.Editor := nil;
  P := nil;
  Size := 0;
  F := FPlugin.Open('::current', 'rw');
  try
    FPlugin.Read(F, 1);
    Fail('read');
  except
    on E: Exception do
      CheckError('read', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_NOEDITOR);
  end;
  try
    FPlugin.Write(F, 'X');
    Fail('write');
  except
    on E: Exception do
      CheckError('write', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_NOEDITOR);
  end;
  try
    FPlugin.SetSize(F, 1);
    Fail('size');
  except
    on E: Exception do
      CheckError('size', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_NOEDITOR);
  end;
  try
    FPlugin.GetBuffer(F, P, Size);
    Fail('buffer');
  except
    on E: Exception do
      CheckError('buffer', E, USER_ERROR_PRG_EDITOR, STR_ERR_EDIT_NOEDITOR);
  end;
end;

{ TTestScriptEndFiles }

procedure TTestScriptEndFiles.SetUp;
var
  G: TGUID;
begin
  CreateGUID(G);
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'thunit_end_' + Copy(GUIDToString(G), 2, 36) + '\';
  ForceDirectories(FDir);
end;

procedure TTestScriptEndFiles.TearDown;
var
  SR: TSearchRec;
begin
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Attr and faDirectory) = 0 then
        SysUtils.DeleteFile(FDir + SR.Name);
    until FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
  RemoveDir(FDir);
end;

function TTestScriptEndFiles.FileText(const Name: string): string;
var
  S: TFileStream;
begin
  S := TFileStream.Create(FDir + Name, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, S.Size);
    if Result <> '' then
      S.ReadBuffer(Result[1], Length(Result));
  finally
    S.Free;
  end;
end;

procedure TTestScriptEndFiles.WriteText(const Name, S: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(FDir + Name, fmCreate);
  try
    if S <> '' then
      F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function TTestScriptEndFiles.IsFree(const Name: string): Boolean;
var
  h: THandle;
begin
  h := FileOpen(FDir + Name, fmOpenReadWrite or fmShareExclusive);
  Result := h <> INVALID_HANDLE_VALUE;
  if Result then
    FileClose(h);
end;

{ the first file cannot be written at the end of the script (locked bytes): the
  second one is written and closed all the same }
procedure TTestScriptEndFiles.ErrorClosesTheOthers;
var
  S: TScript;
  h: THandle;
  Error: string;
begin
  WriteText('a.bin', '..........');
  WriteText('b.bin', '');
  Error := '';
  // bytes 3 to 9 cannot be written
  h := FileOpen(FDir + 'a.bin', fmOpenRead or fmShareDenyNone);
  AssertTrue('opened', h <> INVALID_HANDLE_VALUE);
  S := TScript.Create;
  try
    AssertTrue('locked', LockFile(h, 3, 0, 7, 0));
    S.LoadFromString('var a file b file'#10 +
      'a = fileopen(''' + FDir + 'a.bin'', ''rw'')'#10 +
      'b = fileopen(''' + FDir + 'b.bin'', ''rwc'')'#10 +
      // the first write goes to the file at once, the second one is collected
      'filewrite a, ''xxx'''#10'filewrite b, ''Hallo '''#10 +
      'filewrite a, ''xxx'''#10'filewrite b, ''Welt!'''#10, 'unittest');
    try
      S.Run;
    except
      on E: Exception do
        Error := E.Message;
    end;
    UnlockFile(h, 0, 0, 10, 0);
    FileClose(h);
    h := INVALID_HANDLE_VALUE;
    AssertTrue('the first file fails at all', (Error <> '') or (FileText('a.bin') = 'xxx.......'));
    AssertTrue('second file closed, error: ' + Error, IsFree('b.bin'));
    AssertEquals('second file written, error: ' + Error, 'Hallo Welt!', FileText('b.bin'));
  finally
    if h <> INVALID_HANDLE_VALUE then
      FileClose(h);
    S.Free;
  end;
end;

{ an event of a form runs after the script has ended and leaves a file open: at
  the latest the next run of the script closes it }
procedure TTestScriptEndFiles.EventFileClosedAtNextRun;
var
  S: TScript;
begin
  WriteText('e.bin', '');
  S := TScript.Create;
  try
    S.LoadFromString('option globalvars, 1'#10'var f file'#10'end'#10'@@l'#10 +
      'f = fileopen(''' + FDir + 'e.bin'', ''rwc'')'#10'filewrite f, ''Hallo'''#10'end', 'unittest');
    S.Run;
    AssertTrue('free before', IsFree('e.bin'));
    S.InjectCall('l');
    S.Run;
    AssertTrue('closed after the next run', IsFree('e.bin'));
    AssertEquals('written', 'Hallo', FileText('e.bin'));
  finally
    S.Free;
  end;
  AssertTrue('closed with the script', IsFree('e.bin'));
end;

initialization
  RegisterTest(TTestPluginFiles);
  RegisterTest(TTestScriptEndFiles);
end.
