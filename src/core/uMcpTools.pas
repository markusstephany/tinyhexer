(*
  Tiny Hexer - mcp tools
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the tools tiny hexer offers over mcp (see uMcpServer).
  they run in the main thread and work on the open editor windows.
*)
unit uMcpTools;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, uMcpShared, uMcpServer, uMcpText, uScriptTools;

type
  TTHMcpTools = class(TMcpToolProvider)
  private
    function ChildOf(Args: TJSONObject): TObject;
    function DoListEditors: string;
    function DoOpenFile(Args: TJSONObject): string;
    function DoReadBytes(Args: TJSONObject): string;
    function DoFind(Args: TJSONObject): string;
    function DoGetSelection(Args: TJSONObject): string;
    function DoSelect(Args: TJSONObject): string;
    function DoInterpret(Args: TJSONObject): string;
    function DoExtractStrings(Args: TJSONObject): string;
    procedure ExtractProgress(const Max, Current: Int64);
    function DoListScripts: string;
    function DoCallTool(const Name: string; Args: TJSONObject; out IsError: Boolean): string;
    procedure TakeEditor(Args: TJSONObject);
    function DoCheckScript(Args: TJSONObject; out Failed: Boolean): string;
    function DoRunScript(Args: TJSONObject; out Failed: Boolean): string;
    function DoScriptTool(const Tool: TScriptTool; Args: TJSONObject; out Failed: Boolean): string;
    function RunFile(const F, Params, Tmp: string; out Failed: Boolean): string;
    function DoScriptHelp(Args: TJSONObject): string;
    function DoSave(Args: TJSONObject; AsNew: Boolean): string;
    function DoClose(Args: TJSONObject): string;
    function DoReadLog(Args: TJSONObject): string;
  public
    function ListTools: TJSONArray; override;
    function CallTool(const Name: string; Args: TJSONObject;
      out IsError: Boolean): string; override;
    function ServerVersion: string; override;
    function ServerText: string; override;
    function Instructions: string; override;
  end;

implementation

uses
  Forms, Math, FileUtil, THDataTypes, THWideTypes, ffmTinyHexer1Main, ffmChild, ffmStructView, THHexEditor,
  THHexEditorEx, THFloat80, uExpression, uScript, uUtils, uHelp, Windows, Dialogs, Controls, THBytes,
  THScriptFiles, uMcpGuard, uMcpConnection, uVclDialogs, THAnsiText, THVersion, uMacro, uLog, uRun, uCmdEffect, uCmdCatalog, uPermit,
  StrUtils, THFileGate, uSearchRange, uExtractStrings, uDataConv, uToolSpec, uScriptCheck;

const
  MAX_READ = 65536;
  MAX_HITS = 1000;
  MAX_STRING = 1000;       // characters of a text in extract_strings
  MAX_STRINGS = 65536;     // of all of them
  CHUNK = 1 shl 20;

function HexOfs(V: Int64): string;
begin
  Result := '0x' + IntToHex(V, 1) + ' (' + IntToStr(V) + ')';
end;

{ TTHMcpTools }

// major.minor of the exe
function TTHMcpTools.ServerVersion: string;
var
  Info: TVSFixedFileInfo;
begin
  FileVersionInfo('', Info);
  Result := Format('%d.%d', [Info.dwFileVersionMS shr 16, Info.dwFileVersionMS and $FFFF]);
end;

function TTHMcpTools.ServerText: string;
begin
  Result := 'Hex editor for Windows';
end;

function TTHMcpTools.Instructions: string;
begin
  Result := 'Tiny Hexer is a hex editor; the user sees every window you open or ' +
    'select. Call list_editors first. Offsets and lengths are bytes; numbers ' +
    'in answers are given as hex and decimal.';
end;

function TTHMcpTools.ListTools: TJSONArray;
var
  T: TScriptTool;
begin
  Result := GetJSON(MCP_TOOLS_JSON) as TJSONArray;
  for T in UsableScriptTools do
    Result.Add(ToolToJson(T.Spec));
end;

function TTHMcpTools.ChildOf(Args: TJSONObject): TObject;
var
  Id: Int64;
begin
  if McpArgHas(Args, 'editor') then
  begin
    Id := McpArgInt(Args, 'editor', 0);
    Result := WindowByNumber(Id);
    if Result = nil then
      raise Exception.CreateFmt('No editor window with id %d (see list_editors)', [Id]);
  end
  else
  begin
    Result := CurrentHChild;
    if Result = nil then
      raise Exception.Create('No editor window is open (see open_file)');
  end;
end;

function ReadAt(E: TCustomTHHexEditor; Ofs, Count: Int64): TBytes;
begin
  Result := nil;
  if Ofs < 0 then
    raise Exception.Create('Offset must not be negative');
  if Ofs > E.DataSize then
    raise Exception.CreateFmt('Offset %s is beyond the end (size %s)',
      [HexOfs(Ofs), HexOfs(E.DataSize)]);
  Count := Min(Count, E.DataSize - Ofs);
  SetLength(Result, Count);
  if Count > 0 then
    E.ReadBuffer(Result[0], Ofs, Count);
end;

function TTHMcpTools.DoListEditors: string;
var
  A: TJSONArray;
  O: TJSONObject;
  C: TfmChild;
  i: Integer;
begin
  A := TJSONArray.Create;
  try
    for i := 0 to fmTinyHexer1Main.EditorChildCount - 1 do
    begin
      C := fmTinyHexer1Main.EditorChildren(i);
      O := TJSONObject.Create;
      O.Add('id', TfmChild(C).Number);
      O.Add('name', C.TabCaption);
      if C.IsDisk then
        O.Add('kind', 'drive')
      else if C.IsVirtual then
        O.Add('kind', 'virtual')
      else
        O.Add('kind', 'file');
      O.Add('path', C.SourceName);
      O.Add('size', C.Editor.DataSize);
      O.Add('readOnly', C.IsReadOnly);
      O.Add('modified', C.Editor.Modified);
      O.Add('active', CurrentHChild = C);
      O.Add('cursor', C.Editor.GetCursorPos);
      O.Add('selectionStart', Min(C.Editor.SelStart, C.Editor.SelEnd));
      O.Add('selectionLength', C.Editor.SelCount);
      A.Add(O);
    end;
  except
    A.Free;
    raise;
  end;
  Result := McpListText('editors', A);
end;

function TTHMcpTools.DoOpenFile(Args: TJSONObject): string;
var
  Path: string;
  E: TTHHexEditorEx;
begin
  Path := McpArgStr(Args, 'path', '');
  if Path = '' then
    raise Exception.Create('path missing');
  if not GateFileExists(Path) then
    raise Exception.Create('File not found: ' + Path);
  E := fmTinyHexer1Main.OpenEditor(ExpandFileName(Path), McpArgBool(Args, 'readOnly', True));
  if E = nil then
    raise Exception.Create('The file was not opened: ' + Path);
  // the file was open already: the user may have chosen a copy without a name
  if TfmChild(E.Parent).SourceName = '' then
    Result := Format('Opened as editor %d: %s, an untitled copy of %s, %s bytes%s',
      [TfmChild(E.Parent).Number, TfmChild(E.Parent).TabCaption, ExpandFileName(Path),
      HexOfs(E.DataSize), BoolToStr((E.Parent as TfmChild).IsReadOnly, ', read-only', '')])
  else
    Result := Format('Opened as editor %d: %s, %s bytes%s',
      [TfmChild(E.Parent).Number, TfmChild(E.Parent).SourceName, HexOfs(E.DataSize),
      BoolToStr((E.Parent as TfmChild).IsReadOnly, ', read-only', '')]);
end;

function TTHMcpTools.DoReadBytes(Args: TJSONObject): string;
var
  C: TfmChild;
  Ofs, Len: Int64;
  B: TBytes;
begin
  C := TfmChild(ChildOf(Args));
  Ofs := McpArgInt(Args, 'offset', 0);
  Len := McpArgInt(Args, 'length', 256);
  if (Len < 0) or (Len > MAX_READ) then
    raise Exception.CreateFmt('length must be 0 to %d', [MAX_READ]);
  B := ReadAt(C.Editor, Ofs, Len);
  if McpArgStr(Args, 'format', 'dump') = 'hex' then
    Result := McpHexBytes(B, '')
  else
    Result := McpHexDump(B, Ofs);
  if Length(B) < Len then
    Result := Result + LineEnding + Format('(end of data, %d bytes read)', [Length(B)]);
end;

function TextBytes(const S, Enc: string): TBytes;
var
  W: UnicodeString;
  A: RawByteString;
  i: Integer;
begin
  Result := nil;
  if (Enc = '') or (Enc = 'utf8') then
  begin
    SetLength(Result, Length(S));
    if S <> '' then
      Move(S[1], Result[0], Length(S));
  end
  else if (Enc = 'utf16le') or (Enc = 'utf16be') then
  begin
    W := UTF8Decode(S);
    SetLength(Result, 2 * Length(W));
    for i := 1 to Length(W) do
      if Enc = 'utf16le' then
      begin
        Result[2 * i - 2] := Ord(W[i]) and $FF;
        Result[2 * i - 1] := Ord(W[i]) shr 8;
      end
      else
      begin
        Result[2 * i - 2] := Ord(W[i]) shr 8;
        Result[2 * i - 1] := Ord(W[i]) and $FF;
      end;
  end
  else if (Enc = 'ansi') or (Enc = 'cp1252') then // cp1252: the former name
  begin
    A := TextToAnsiBytes(S);
    SetLength(Result, Length(A));
    if A <> '' then
      Move(A[1], Result[0], Length(A));
  end
  else
    raise Exception.Create('Unknown encoding: ' + Enc);
end;

function LowAscii(B: Byte): Byte; inline;
begin
  if B in [Ord('A')..Ord('Z')] then
    Result := B + 32
  else
    Result := B;
end;

type
  // some bytes in an editor, as uSearchRange needs it
  TByteSearch = class
    Editor: TCustomTHHexEditor;
    Bytes: TBytes;
    NoCase: Boolean; // Bytes are lower case then
    // utf-16: the place of the low byte in each character, 0 or 1; else -1
    LowByte: Integer;
    constructor Create;
    // the byte at Index of the text at P in lower case
    function Lower(P: PByte; Index: Integer): Byte; inline;
    function Find(Start, Stop: Int64; out Len: Int64): Int64;
  end;

constructor TByteSearch.Create;
begin
  inherited Create;
  LowByte := -1;
end;

function TByteSearch.Lower(P: PByte; Index: Integer): Byte;
begin
  Result := P[Index];
  // half of a character that is no ascii letter
  if (LowByte >= 0) and ((Index and 1 <> LowByte) or (P[Index xor 1] <> 0)) then
    Exit;
  Result := LowAscii(Result);
end;

function TByteSearch.Find(Start, Stop: Int64; out Len: Int64): Int64;
const
  PART_MIN = 4096;
var
  Buf: TBytes;
  Part, Got: Int64;
  i, j, n: Integer;
begin
  Buf := nil;
  n := Length(Bytes);
  Len := n;
  Part := PART_MIN;
  while Start + n - 1 <= Stop do
  begin
    if IsEscOrMenuPressed then
      raise Exception.Create('The user cancelled the search.');
    Got := Min(Part + n - 1, Stop - Start + 1);
    SetLength(Buf, Got);
    Editor.ReadBuffer(Buf[0], Start, Got);
    for i := 0 to Got - n do
    begin
      j := 0;
      if NoCase then
        while (j < n) and (Lower(@Buf[i], j) = Bytes[j]) do
          Inc(j)
      else
        while (j < n) and (Buf[i + j] = Bytes[j]) do
          Inc(j);
      if j = n then
        Exit(Start + i);
    end;
    Inc(Start, Got - n + 1);
    Part := Min(Part * 2, CHUNK);
  end;
  Result := -1;
end;

function TTHMcpTools.DoFind(Args: TJSONObject): string;
var
  C: TfmChild;
  S: TByteSearch;
  R: TRangeSearch;
  From, Hit, Len: Int64;
  MaxHits, Hits, i, n: Integer;
  Backwards, Wrap, Other: Boolean;
  SL: TStringList;
begin
  C := TfmChild(ChildOf(Args));
  S := TByteSearch.Create;
  SL := TStringList.Create;
  try
    S.Editor := C.Editor;
    if McpArgStr(Args, 'hex', '') <> '' then
      S.Bytes := McpHexToBytes(McpArgStr(Args, 'hex', ''))
    else if McpArgStr(Args, 'text', '') <> '' then
    begin
      S.Bytes := TextBytes(McpArgStr(Args, 'text', ''), McpArgStr(Args, 'encoding', 'utf8'));
      S.NoCase := McpArgBool(Args, 'ignoreCase', False);
      case McpArgStr(Args, 'encoding', '') of
        'utf16le': S.LowByte := 0;
        'utf16be': S.LowByte := 1;
      end;
    end
    else
      raise Exception.Create('hex or text missing');
    n := Length(S.Bytes);
    if S.NoCase then
      for i := 0 to n - 1 do
        S.Bytes[i] := S.Lower(@S.Bytes[0], i);
    MaxHits := EnsureRange(McpArgInt(Args, 'maxResults', 20), 1, MAX_HITS);
    Backwards := McpArgBool(Args, 'backwards', False);
    // as in the find dialog
    Wrap := McpArgBool(Args, 'wrap', False) and not C.IsDisk;
    R := Default(TRangeSearch);
    R.Find := @S.Find;
    R.MaxLen := n;
    R.Last := C.Editor.DataSize - 1;
    if McpArgBool(Args, 'selection', False) then
    begin
      if C.Editor.SelCount = 0 then
        raise Exception.Create('Nothing is selected in this editor (see select)');
      R.First := Min(C.Editor.SelStart, C.Editor.SelEnd);
      R.Last := Max(C.Editor.SelStart, C.Editor.SelEnd);
    end;
    if Backwards then
      From := McpArgInt(Args, 'from', R.Last + 1)
    else
      From := McpArgInt(Args, 'from', R.First);
    From := EnsureRange(From, R.First, R.Last + 1);
    Hits := 0;
    Hit := R.Next(Backwards, From, Len);
    Other := False;
    repeat
      while (Hit >= 0) and (Hits < MaxHits) do
      begin
        Inc(Hits);
        SL.Add(HexOfs(Hit));
        if Backwards then
          Hit := R.Next(True, Hit + n - 1, Len)
        else
          Hit := R.Next(False, Hit + 1, Len);
      end;
      if Other or not Wrap or (Hits >= MaxHits) then
        Break;
      // the hits left at the other side
      Other := True;
      if Backwards then
        R.First := Max(R.First, From - n + 1)
      else
        R.Last := Min(R.Last, From + n - 2);
      Hit := R.Next(Backwards, IfThen(Backwards, R.Last + 1, R.First), Len);
      if Hit >= 0 then
        SL.Add(IfThen(Backwards, 'from the end on:', 'from the start on:'));
    until False;
    if Hits = 0 then
      Result := 'Not found'
    else
      Result := Format('%d hit(s)%s:', [Hits, BoolToStr(Hits >= MaxHits,
        ' (stopped at maxResults)', '')]) + LineEnding + TrimRight(SL.Text);
  finally
    SL.Free;
    S.Free;
  end;
end;

function TTHMcpTools.DoGetSelection(Args: TJSONObject): string;
var
  C: TfmChild;
begin
  C := TfmChild(ChildOf(Args));
  with C.Editor do
    if SelCount > 0 then
      Result := Format('Editor %d: cursor %s, selection %s to %s, %s bytes',
        [TfmChild(C).Number, HexOfs(GetCursorPos), HexOfs(Min(SelStart, SelEnd)),
        HexOfs(Max(SelStart, SelEnd)), HexOfs(SelCount)])
    else
      Result := Format('Editor %d: cursor %s, no selection',
        [TfmChild(C).Number, HexOfs(GetCursorPos)]);
end;

function TTHMcpTools.DoSelect(Args: TJSONObject): string;
var
  C: TfmChild;
  Ofs, Len: Int64;
begin
  C := TfmChild(ChildOf(Args));
  Ofs := McpArgInt(Args, 'offset', -1);
  Len := McpArgInt(Args, 'length', 0);
  if C.Editor.DataSize = 0 then
    raise Exception.Create('The editor window is empty');
  if (Ofs < 0) or (Ofs >= C.Editor.DataSize) then
    raise Exception.CreateFmt('offset must be 0 to %s', [HexOfs(C.Editor.DataSize - 1)]);
  if (Len < 0) or (Ofs + Len > C.Editor.DataSize) then
    raise Exception.Create('The range reaches beyond the end');
  C.BringToFront;
  C.Show;
  C.Editor.SelStart := Ofs;
  if Len > 0 then
    C.Editor.SelCount := Len;
  C.Editor.CenterCursorPosition;
  Result := DoGetSelection(Args);
end;

function TTHMcpTools.DoInterpret(Args: TJSONObject): string;
var
  C: TfmChild;
  Ofs: Int64;
  B: TBytes;
  SL: TStringList;

  // one value: whole numbers without and with sign and as hex number
  function Text(T: TDataType; const V: TDataBytes): string;
  var
    I: Int64;
  begin
    if not T.Valid(V) then
      Exit('no valid value');
    if T is TIntegerType then
    begin
      I := TIntegerType(T).AsInt(V);
      Result := UIntToStr(QWord(I));
      if T.Size < 8 then
        if I >= Int64(1) shl (8 * T.Size - 1) then
          I := I - Int64(1) shl (8 * T.Size);
      Result := Format('%s / %d (0x%s)', [Result, I, T.ToText(V, dbHex)]);
    end
    else if T is TWideIntType then
      Result := Format('%s / %s (0x%s)', [T.ToText(V, dbDec),
        FindDataType('s128').ToText(V, dbDec), T.ToText(V, dbHex)])
    else
      Result := T.ToText(V, dbDec);
  end;

var
  T: TDataType;
  LE, BE: TDataBytes;
  i: Integer;
begin
  C := TfmChild(ChildOf(Args));
  Ofs := McpArgInt(Args, 'offset', C.Editor.GetCursorPos);
  B := ReadAt(C.Editor, Ofs, 16);
  if Length(B) = 0 then
    raise Exception.Create('No bytes at this offset');
  SL := TStringList.Create;
  try
    // B holds at most 16 bytes: one line
    SL.Add('Offset ' + HexOfs(Ofs) + ': ' + McpHexBytes(B, ' '));
    for i := 0 to DataTypeCount - 1 do
    begin
      T := DataTypes(i);
      if (T.Short = '') or (T.Size > Length(B)) then
        Continue;
      Move(B[0], LE, T.Size);
      BE := LE;
      T.ChangeOrder(BE);
      SL.Add(Format('%-8s LE: %s   BE: %s', [T.Short, Text(T, LE), Text(T, BE)]));
    end;
    SL.Add('chars    ' + McpPrintable(B));
    Result := TrimRight(SL.Text);
  finally
    SL.Free;
  end;
end;

procedure TTHMcpTools.ExtractProgress(const Max, Current: Int64);
begin
  if IsEscOrMenuPressed then
    raise Exception.Create('The user cancelled the search.');
end;

function TTHMcpTools.DoExtractStrings(Args: TJSONObject): string;
var
  C: TfmChild;
  P: TExtractParams;
  F: TFoundString;
  Found: TFoundStrings;
  Cs, S: string;
  SL: TStringList;
  Size: Integer;
begin
  C := TfmChild(ChildOf(Args));
  P := DefExtractParams;
  Cs := McpArgStr(Args, 'charset', 'ascii+utf16');
  P.Charset := StringCharset(Cs, C.Editor.Charset.Id);
  if P.Charset < 0 then
    raise Exception.CreateFmt('Unknown character set: %s', [Cs]);
  P.MinLength := EnsureRange(McpArgInt(Args, 'minLength', P.MinLength), 1, MaxInt);
  P.Chars := McpArgStr(Args, 'chars', P.Chars);
  P.StartChars := McpArgStr(Args, 'startChars', '');
  P.From := McpArgInt(Args, 'from', 0);
  if (P.From < 0) or (P.From > C.Editor.DataSize) then
    raise Exception.CreateFmt('Offset %s is not in the data (size %s)',
      [HexOfs(P.From), HexOfs(C.Editor.DataSize)]);
  P.Length := McpArgInt(Args, 'length', -1);
  P.MaxResults := EnsureRange(McpArgInt(Args, 'maxResults', P.MaxResults), 1, MAX_HITS);
  P.MaxText := MAX_STRING;
  Found := ExtractEditorStrings(C.Editor, P, @ExtractProgress);
  if Found = nil then
    Exit('Not found');
  // too much for one answer: the first ones in the data
  Size := 0;
  for F in Found do
    Inc(Size, Length(F.Text));
  while (Size > MAX_STRINGS) and (Length(Found) > 1) do
  begin
    Dec(Size, Length(Found[High(Found)].Text));
    SetLength(Found, Length(Found) - 1);
    P.MaxResults := Length(Found);
  end;
  F := Found[High(Found)];
  if Length(Found) >= P.MaxResults then
    Result := Format('%d text(s) (stopped, go on with from = %d):',
      [Length(Found), F.Offset + F.Length])
  else
    Result := Format('%d text(s):', [Length(Found)]);
  if McpArgBool(Args, 'sort', False) then
    SortStrings(Found);
  SL := TStringList.Create;
  try
    for F in Found do
    begin
      S := UTF8Encode(F.Text);
      if F.Cut then
        S := S + ' ... (cut)';
      SL.Add(Format('%s, %d bytes%s: %s', [HexOfs(F.Offset), F.Length,
        StrUtils.IfThen(F.Wide, ', UTF-16'), S]));
    end;
    Result := Result + LineEnding + TrimRight(SL.Text);
  finally
    SL.Free;
  end;
end;

function TTHMcpTools.DoListScripts: string;
var
  L: TStringList;
  SL: TStringList;
  i: Integer;
  Err, Kind: string;
  O: TScriptOptions;
begin
  L := FindAllFiles(ScriptsFolder, SCRIPT_FILE_MASK, True);
  SL := TStringList.Create;
  try
    L.Sort;
    for i := 0 to L.Count - 1 do
    begin
      // dlls of scripts and parts for INCLUDE: nothing to run
      if (Pos(PathDelim + SCRIPTS_LIB + PathDelim, L[i]) > 0) or
        (Pos(PathDelim + SCRIPTS_INC + PathDelim, L[i]) > 0) then
        Continue;
      Err := '';
      O := ScriptGetOptions(L[i], Err);
      if O.Target = SCRIPT_TYPE_STRUCTVIEW then
        Kind := 'structure viewer'
      else
        Kind := 'script';
      SL.Add(Copy(L[i], Length(ScriptsFolder) + 1, MaxInt) + #9 + Kind + IfThen(O.Title <> '', #9 + O.Title));
    end;
    Result := TrimRight(SL.Text);
  finally
    SL.Free;
    L.Free;
  end;
end;

{ the questions of uMcpGuard in the program. allow, perhaps AMore (it means
  AMoreAnswer) and deny; deny is the default, also for escape and closing.
  the owner comes from the rule of the dialogs (DialogOwner): the active
  window, else the main window or the dialog that blocks it }
function AskPerson(const ACaption, ATitle, AText, AMore: string;
  AMoreAnswer: TMcpAnswer; AYesNo: Boolean): TMcpAnswer;
var
  F: TForm;
  Text: string;
begin
  ShowProgram;
  Text := AText;
  if ATitle <> '' then
    Text := ATitle + LineEnding + LineEnding + AText;
  if AMore <> '' then
    F := CreateChoiceDialog('', Text, mtWarning, ['&Allow', AMore, '&Deny'], [mrYes, mrAll, mrNo], 2, 2)
  else if AYesNo then
    F := CreateMessageDialog(Text, mtConfirmation, [mbYes, mbNo], mbNo)
  else
    F := CreateChoiceDialog('', Text, mtWarning, ['&Allow', '&Deny'], [mrYes, mrNo], 1, 1);
  try
    TTHSimpleDialog(F).OnlyForUser := True;
    F.Caption := ACaption;
    F.Position := poScreenCenter;
    case F.ShowModal of
      mrYes:
        Result := maAllow;
      mrAll:
        Result := AMoreAnswer;
    else
      Result := maDeny;
    end;
  finally
    F.Free;
  end;
end;

function McpAsk(const ATitle, AText: string; OfferMore: Boolean): TMcpAnswer;
begin
  Result := AskPerson('Tiny Hexer - AI tool', ATitle, AText,
    StrUtils.IfThen(OfferMore, 'Allow for this &folder until disconnected'), maAllowFolder, False);
end;

function AskForScript(const ATitle, AText: string; OfferMore: Boolean): TMcpAnswer;
var
  Text: string;
begin
  Text := AText;
  if OfferMore then
    Text := Text + LineEnding + LineEnding + 'With "Don''t ask again for this script", ' +
      'the script then does all further steps without asking, until it ends.';
  Result := AskPerson('Tiny Hexer - Script', ATitle, Text,
    StrUtils.IfThen(OfferMore, 'Don''t ask a&gain for this script'), maAllowAll, True);
end;

function TTHMcpTools.DoSave(Args: TJSONObject; AsNew: Boolean): string;
var
  C: TfmChild;
  E: TTHHexEditorEx;
  Path, Bak, Note: string;
  Existed: Boolean;
begin
  C := TfmChild(ChildOf(Args));
  E := C.Editor;
  Existed := False;
  Note := '';
  if AsNew then
  begin
    Path := McpArgStr(Args, 'path', '');
    if Path = '' then
      raise Exception.Create('path missing');
    Path := ExpandFileName(Path);
    // one question for all of it, before anything looks at the path
    Bak := E.BackupName(Path);
    PermitCheck(ceFileWrite, Path, Bak);
    if DirectoryExists(Path) then
      raise Exception.Create('path is a folder: ' + Path);
    if not DirectoryExists(ExtractFileDir(Path)) then
      raise Exception.Create('The folder does not exist: ' + ExtractFileDir(Path));
    Existed := FileExists(Path);
  end
  else
  begin
    if C.IsDisk or C.IsVirtual or (not E.HasFile) then
      raise Exception.Create('This window has no file to save to; use save_as');
    if C.IsReadOnly then
      raise Exception.Create('The window or its file is read-only; use save_as for a new file');
    if not E.Modified then
      Exit(Format('Editor %d has no changes to save', [TfmChild(C).Number]));
  end;
  if AsNew then
  begin
    // the same way as the menu: the editor makes the backup while replacing
    C.SaveAs(Path);
    if Existed and (Bak <> '') then
      Note := '; the file existed and was overwritten, backup: ' + Bak
    else if Existed then
      Note := '; the file existed and was overwritten';
  end
  else
    C.SaveFile;
  Result := Format('Saved editor %d to %s (%d bytes)%s', [TfmChild(C).Number, E.FileName, E.DataSize, Note]);
end;

function TTHMcpTools.DoClose(Args: TJSONObject): string;
var
  C: TfmChild;
  Id: Integer;
  Name: string;
begin
  C := TfmChild(ChildOf(Args));
  Id := TfmChild(C).Number;
  Name := C.TabCaption;
  if C.Editor.Modified then
  begin
    PermitStep('Close an editor window with unsaved changes',
      CmdCall(ceEditorDiscard, Name));
    C.DiscardChanges := True; // the user agreed: no second question
  end;
  C.Close;
  Result := Format('Closed editor %d (%s)', [Id, Name]);
end;

function TTHMcpTools.DoReadLog(Args: TJSONObject): string;
var
  L: TLogLevel;
begin
  if not LogLevelFromName(McpArgStr(Args, 'level', 'TRACE'), L) or (L = llOff) then
    raise Exception.Create('Unknown level: ' + McpArgStr(Args, 'level', ''));
  if LogRecent = nil then
    raise Exception.Create('The log is not running');
  // what is still queued belongs to it
  LogFlush;
  Result := LogRecentText(LogRecent, L, Trim(McpArgStr(Args, 'category', '')),
    EnsureRange(McpArgInt(Args, 'count', 100), 1, 1000));
  if Result = '' then
    Result := 'No entries.';
end;

function TTHMcpTools.DoScriptHelp(Args: TJSONObject): string;
var
  Topic, Fn, Term, Other, Others: string;
begin
  Topic := LowerCase(McpArgStr(Args, 'topic', 'overview'));
  if HelpFolder = '' then
    raise Exception.Create('The help of Tiny Hexer is not installed');
  Fn := HelpTopicPage('script.' + Topic);
  if Fn = '' then
    raise Exception.Create('Unknown topic: ' + Topic);
  Term := McpArgStr(Args, 'find', '');
  if Term = '' then
    Result := McpHelpPage(ReadTextFileUtf8(Fn))
  else
  begin
    Result := McpHelpFind(ReadTextFileUtf8(Fn), Term);
    if Result = '' then
    begin
      Result := 'Nothing found for "' + Term + '" in ' + Topic;
      // another page may have it
      Others := '';
      for Other in SCRIPT_HELP_TOPICS do
      begin
        Fn := HelpTopicPage('script.' + Other);
        if (Other <> Topic) and (Fn <> '') and (McpHelpFind(ReadTextFileUtf8(Fn), Term) <> '') then
          Others := Others + ', ' + Other;
      end;
      if Others <> '' then
        Result := Result + '. Other topics have it: ' + Copy(Others, 3, MaxInt);
    end;
  end;
end;

// what the user was asked, and the answer
procedure AddAsked(var Text: string; const Asked: string);
begin
  if Asked = '' then
    Exit;
  if Text <> '' then
    Text := Text + LineEnding + LineEnding;
  Text := Text + 'Asked the user before acting outside the editor:' + LineEnding +
    '- ' + StringReplace(Asked, LineEnding, LineEnding + '- ', [rfReplaceAll]);
end;

// the editor window of the call becomes the current one, for a script
procedure TTHMcpTools.TakeEditor(Args: TJSONObject);
var
  C: TObject;
begin
  if not McpArgHas(Args, TOOL_ARG_EDITOR) then
    Exit;
  C := ChildOf(Args);
  TForm(C).BringToFront;
  TForm(C).Show;
  // better nothing than the wrong file
  if CurrentHChild <> C then
    raise Exception.CreateFmt('Editor %d cannot be made the current one, the script was not run',
      [McpArgInt(Args, TOOL_ARG_EDITOR, 0)]);
end;

function TTHMcpTools.DoScriptTool(const Tool: TScriptTool; Args: TJSONObject;
  out Failed: Boolean): string;
var
  Params: string;
begin
  Params := ToolScriptParams(Tool.Spec, Args);
  TakeEditor(Args);
  Result := RunFile(ScriptsFolder + Tool.FileName, Params, '', Failed);
end;

// a full path or a name from list_scripts
function FindScript(const F: string): string;
begin
  if GateFileExists(F) then
    Result := F
  else if FileExists(ScriptsFolder + F) then
    Result := ScriptsFolder + F
  else if FileExists(ScriptsFolder + F + SCRIPT_EXT) then
    Result := ScriptsFolder + F + SCRIPT_EXT
  else
    raise Exception.Create('Script not found: ' + F + ' (see list_scripts)');
end;

function TTHMcpTools.DoCheckScript(Args: TJSONObject; out Failed: Boolean): string;
var
  F, Txt: string;
  Problems: TScriptProblems;
begin
  F := McpArgStr(Args, 'file', '');
  Txt := McpArgStr(Args, 'script', '');
  if (F = '') and (Txt = '') then
    raise Exception.Create('file or script missing');
  if Txt <> '' then
    Problems := CheckScriptText(Txt)
  else
    Problems := CheckScriptFile(FindScript(F));
  Failed := Problems <> nil;
  if Failed then
    Result := ScriptProblemsText(Problems)
  else
    Result := 'No errors found. The script was not run.';
end;

function TTHMcpTools.DoRunScript(Args: TJSONObject; out Failed: Boolean): string;
var
  F, Tmp, Txt: string;
  SL: TStringList;
begin
  Tmp := '';
  F := McpArgStr(Args, 'file', '');
  Txt := McpArgStr(Args, 'script', '');
  if (F = '') and (Txt = '') then
    raise Exception.Create('file or script missing');
  TakeEditor(Args);
  if Txt <> '' then
  begin
    // in the temp folder of the options, a new name for every call; the
    // prefix gives LOGWRITE the category Script.mcp
    Tmp := GetTempNameExt(SCRIPT_EXT, MCP_SCRIPT_PREFIX);
    try
      SL := TStringList.Create;
      try
        SL.Text := Txt;
        WriteFileAtomic(Tmp, SL.Text);
      finally
        SL.Free;
      end;
    except
      // the name is reserved as an empty file: do not leave it behind
      OwnDelete(Tmp);
      raise;
    end;
    F := Tmp;
    ToolScriptFile := Tmp;
  end
  else
    F := FindScript(F);
  Result := RunFile(F, McpArgStr(Args, 'params', ''), Tmp, Failed);
end;

// Tmp: the file of a script text, deleted at the end
function TTHMcpTools.RunFile(const F, Params, Tmp: string; out Failed: Boolean): string;
var
  Log, OldLog, Err, Asked: string;
  OldExit: LongInt;
  SL: TStringList;
  IsStruct: Boolean;
begin
  Err := '';
  IsStruct := ScriptGetOptions(F, Err).Target = SCRIPT_TYPE_STRUCTVIEW;
  // messages and errors to a log instead of message boxes (as in /BATCH)
  // (a new name, an old log must not be read as this one's)
  try
    Log := GetTempNameExt('.log');
  except
    ToolScriptFile := '';
    if Tmp <> '' then
      OwnDelete(Tmp);
    raise;
  end;
  OldLog := SCRIPT_LOG;
  OldExit := ExitCode;
  SCRIPT_LOG := Log;
  // everything that acts outside the editor asks the user (uPermit)
  try
    try
      fmTinyHexer1Main.ExecuteScript(F, Params, akAi);
      // a structure viewer script runs in the window; wait for its end
      while IsStruct and TfmStructView.IsMade and fmStructView.IsScriptRunning do
      begin
        Application.ProcessMessages;
        Sleep(10);
      end;
    except
      on E: Exception do
        BatchLog('ERROR', E.Message, True);
    end;
  finally
    Asked := McpGuardEnd;
    ToolScriptFile := '';
    SCRIPT_LOG := OldLog;
    ExitCode := OldExit; // an error of the script is no error of the program
    if Tmp <> '' then
      OwnDelete(Tmp);
  end;
  Result := '';
  Failed := False;
  if FileExists(Log) then
  begin
    SL := TStringList.Create;
    try
      SL.Text := ReadTextFileUtf8(Log);
      Result := TrimRight(SL.Text);
      Failed := (Pos('ERROR:', Result) = 1) or (Pos(LineEnding + 'ERROR:', Result) > 0);
    finally
      SL.Free;
      OwnDelete(Log);
    end;
  end;
  if RunInterrupted then
  begin
    Failed := True;
    if Result <> '' then
      Result := Result + LineEnding;
    Result := Result + 'ERROR: ' + RunInterruptedAt + 'the user cancelled the script.';
  end;
  if IsStruct and TfmStructView.IsMade then
  begin
    if Result <> '' then
      Result := Result + LineEnding + LineEnding;
    Result := Result + 'Structure viewer:' + LineEnding + fmStructView.OutputText;
  end;
  if Result = '' then
    Result := 'Done (no messages).';
  AddAsked(Result, Asked);
end;

// the request is served from any message loop of the program: while the user has a dialog
// open or a script runs, tools that change windows, selections or files would work under it.
// check_script may ask whether it can read a file
// says why it is busy, '' if it is not
function BusyWith: string;
begin
  Result := OpenDialogText;
  if Result <> '' then
    Exit(Result + '. Only the user can close it');
  if RunActive or (Assigned(fmStructView) and fmStructView.IsScriptRunning) then
    Exit('a script or another tool runs');
  if (Application.ModalLevel > 0) or ProgramBusy then
    Result := 'a file dialog is open or data is exported';
end;

// every tool acts as the ai; a small one can come while another one runs
function TTHMcpTools.CallTool(const Name: string; Args: TJSONObject;
  out IsError: Boolean): string;
var
  Depth, Call: Integer;
  First, Paused, IsScript: Boolean;
  Asked, Busy: string;
  Tool: TScriptTool;
begin
  // before the ai acts: the program itself looks at the files
  IsScript := FindUsableTool(Name, Tool) or (Name = 'run_script');
  if ((Name = 'open_file') or (Name = 'find') or (Name = 'extract_strings') or (Name = 'select') or IsScript or
    (Name = 'save') or (Name = 'save_as') or (Name = 'close') or (Name = 'check_script')) then
  begin
    Busy := BusyWith;
    if Busy <> '' then
    begin
      IsError := True;
      Exit('Tiny Hexer is busy: ' + Busy + '. Try again in a moment.');
    end;
  end;
  First := not AiActive;
  if First then
    McpGuardBegin(IsScript);
  Depth := RunBegin(akAi, Name);
  SetActorConnection(McpRequestOf);
  Call := PermitCallBegin;
  // what an ai tool does is not part of the user's macro (and the temporary file
  // of a script would be gone when it is played back)
  Paused := IsMacroPaused;
  PauseMacro;
  try
    if Tool.FileName <> '' then
      Result := DoScriptTool(Tool, Args, IsError)
    else
      Result := DoCallTool(Name, Args, IsError);
    PermitCallCheck;
  finally
    PermitCallEnd(Call);
    if not Paused then
      ResumeMacro;
    RunEnd(Depth);
    // RunFile has already ended it with the script; this is for all other tools
    Asked := '';
    if First then
      Asked := McpGuardEnd;
  end;
  AddAsked(Result, Asked);
end;

function TTHMcpTools.DoCallTool(const Name: string; Args: TJSONObject;
  out IsError: Boolean): string;
begin
  IsError := False;
  if Name = 'list_editors' then
    Result := DoListEditors
  else if Name = 'open_file' then
    Result := DoOpenFile(Args)
  else if Name = 'read_bytes' then
    Result := DoReadBytes(Args)
  else if Name = 'find' then
    Result := DoFind(Args)
  else if Name = 'get_selection' then
    Result := DoGetSelection(Args)
  else if Name = 'select' then
    Result := DoSelect(Args)
  else if Name = 'interpret' then
    Result := DoInterpret(Args)
  else if Name = 'extract_strings' then
    Result := DoExtractStrings(Args)
  else if Name = 'list_scripts' then
    Result := DoListScripts
  else if Name = 'run_script' then
    Result := DoRunScript(Args, IsError)
  else if Name = 'check_script' then
    Result := DoCheckScript(Args, IsError)
  else if Name = 'script_help' then
    Result := DoScriptHelp(Args)
  else if Name = 'save' then
    Result := DoSave(Args, False)
  else if Name = 'save_as' then
    Result := DoSave(Args, True)
  else if Name = 'close' then
    Result := DoClose(Args)
  else if Name = 'read_log' then
    Result := DoReadLog(Args)
  else
    raise EMcpUnknownTool.Create('Unknown tool: ' + Name);
end;

initialization
  McpAskUser := @McpAsk;
  PermitAsk := @McpPermitAsk;
  ScriptAskUser := @AskForScript;

end.
