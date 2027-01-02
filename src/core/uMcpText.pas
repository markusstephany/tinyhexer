(*
  Tiny Hexer - mcp text helpers
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  text helpers of the mcp tools (uMcpTools), without forms, so that the unit
  tests reach them.
*)
unit uMcpText;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, fpjson, THHtmlText;

{ the bytes of a hex string ("4D 5A", "4d5a", "0x4D,0x5A"); raises on odd or
  invalid digits }
function McpHexToBytes(const S: string): TBytes;
// the bytes as upper case hex pairs with Sep between them
function McpHexBytes(const Data: TBytes; const Sep: string): string;
// the bytes as characters, '.' for all but printable ascii
function McpPrintable(const Data: TBytes): string;
// classic hex dump: offset, 16 bytes, characters
function McpHexDump(const Data: TBytes; StartOffset: Int64): string;
// the text of an html page (tags out, entities resolved, <br>/<p> as lines)
function McpHtmlToText(const Html: string): string;
const
  // the topics of script_help, each with a line in help/data/topics.txt
  SCRIPT_HELP_TOPICS: array[0..10] of string = ('overview', 'types', 'vars', 'op', 'expr', 'commands', 'funcs',
    'guifuncs', 'directives', 'fileprops', 'actions');

{ a page of the script help as text; of a long one with entries only the signature and the
  first sentence of each }
function McpHelpPage(const Html: string): string;
{ what the help page says about Term: the whole entry of the function, command or
  directive with this name, otherwise the paragraphs with the word; '' for none }
function McpHelpFind(const Html, Term: string): string;

{ the arguments of a tool call: Def when the argument is missing or of
  another type; Args may be nil }
function McpArgHas(Args: TJSONObject; const Name: string): Boolean;
function McpArgInt(Args: TJSONObject; const Name: string; Def: Int64): Int64;
function McpArgStr(Args: TJSONObject; const Name, Def: string): string;
function McpArgBool(Args: TJSONObject; const Name: string; Def: Boolean): Boolean;

const
  MCP_GUARD_MAX_TEXT = 400;

  // the answer to tools/list (uMcpTools), here so that the unit tests parse it
  MCP_TOOLS_JSON =
    '[' +
    '{"name":"list_editors","description":"Lists the open editor windows of Tiny Hexer ' +
      '(files, drives, process memory) with id, name, size, read-only and modified state, ' +
      'the active one and its selection. Use the id as \"editor\" in the other tools; for scripts it is the <number> in ::window:<number>.",' +
      '"inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"open_file","description":"Opens a file in a new editor window of Tiny Hexer ' +
      '(read-only unless readOnly is false: the data cannot be changed) and returns its ' +
      'editor id. An already open ' +
      'file is opened as a further copy without a file, read-only unless readOnly is ' +
      'false. The user is asked first, except for ' +
      'files in folders released for reading; the answer may be no.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"path":{"type":"string","description":"Full path of the file"},' +
        '"readOnly":{"type":"boolean","description":"Open read-only (default true)"}},' +
      '"required":["path"]}},' +
    '{"name":"read_bytes","description":"Reads bytes of an editor window as a hex dump ' +
      '(offset, 16 bytes per line, characters) or as plain hex. At most 65536 bytes per call.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"},' +
        '"offset":{"type":"integer","description":"Start offset (default 0)"},' +
        '"length":{"type":"integer","description":"Number of bytes (default 256)"},' +
        '"format":{"type":"string","enum":["dump","hex"],"description":"dump (default) or hex"}}}},' +
    '{"name":"find","description":"Searches bytes (hex) or text in an editor window and ' +
      'returns the offsets of the hits.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"},' +
        '"hex":{"type":"string","description":"Bytes to find, e.g. \"50 4B 03 04\""},' +
        '"text":{"type":"string","description":"Text to find (instead of hex)"},' +
        '"encoding":{"type":"string","enum":["utf8","utf16le","utf16be","ansi"],' +
          '"description":"Encoding of text (default utf8; ansi = the Windows ANSI code page of the system, usually cp1252)"},' +
        '"ignoreCase":{"type":"boolean","description":"Ignore the case of ASCII letters (text only)"},' +
        '"from":{"type":"integer","description":"Start offset (default 0). Backwards: only hits that end before it (default: the end)"},' +
        '"backwards":{"type":"boolean","description":"List the hits from the last to the first"},' +
        '"selection":{"type":"boolean","description":"Search only in the selected bytes (see get_selection)"},' +
        '"wrap":{"type":"boolean","description":"Go on at the other end, up to from (not in drives)"},' +
        '"maxResults":{"type":"integer","description":"Maximum number of hits (default 20, at most 1000)"}}}},' +
    '{"name":"get_selection","description":"Returns cursor position and selection of an editor window.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"}}}},' +
    '{"name":"select","description":"Brings an editor window to the front and selects a ' +
      'range (length 0: only moves the cursor), so the user sees it.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"},' +
        '"offset":{"type":"integer","description":"Start offset"},' +
        '"length":{"type":"integer","description":"Number of bytes (default 0)"}},' +
      '"required":["offset"]}},' +
    '{"name":"interpret","description":"Interprets the bytes at an offset as the common ' +
      'data types (integers signed and unsigned in little and big endian, floats with ' +
      '16, 32, 64 and 80 bits and of IBM, characters, dates and times, GUID), like the value ' +
      'editor of Tiny Hexer. A setting of the user decides whether floats have up to 18 digits (2.79999995231628418) or ' +
      'only as many as needed to get the same bytes (2.8).",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"},' +
        '"offset":{"type":"integer","description":"Offset (default: the cursor position)"}}}},' +
    '{"name":"extract_strings","description":"Finds texts in the data of an editor ' +
      'window and returns their offsets, lengths in bytes and the texts. To go on after ' +
      'the last one, call it again with from.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"},' +
        '"charset":{"type":"string","enum":["ascii+utf16","ansi","dos","ascii","mac","ebcdic",' +
          '"utf16","utf8","custom","editor"],"description":"Character set (default ascii+utf16: ' +
          'texts of both; utf16: two bytes for a character, in both byte orders and at even ' +
          'and odd offsets; editor: the one the window shows)"},' +
        '"minLength":{"type":"integer","description":"Minimum number of characters (default 4)"},' +
        '"chars":{"type":"string","description":"Accepted characters (default: a tab and the ' +
          'printable characters of ASCII, with utf8 all beyond ASCII, too). Escapes: ?QM = ?, ?SP, ?HT, ?VT, ?LF, ?FF, ?CR, ' +
          '?X0041 = code of a character"},' +
        '"startChars":{"type":"string","description":"Characters a text must start with ' +
          '(default: chars)"},' +
        '"from":{"type":"integer","description":"Start offset (default 0)"},' +
        '"length":{"type":"integer","description":"Number of bytes to search (default: up to the end)"},' +
        '"maxResults":{"type":"integer","description":"Maximum number of texts (default 100, at most 1000)"},' +
        '"sort":{"type":"boolean","description":"Sort by text instead of by offset"}}}},' +
    '{"name":"list_scripts","description":"Lists the scripts that come with Tiny Hexer ' +
      '(structure viewers for ZIP, PE, FAT, ..., extracting strings, checksums, ...) with ' +
      'their title; run them with run_script.",' +
      '"inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"run_script","description":"Runs a Tiny Hexer script in the program the user ' +
      'sees: a script file (full path or a name from list_scripts) or script text. Scripts ' +
      'work on the active editor window. Messages (MSGBOX) and errors are returned instead ' +
      'of shown; a structure viewer script returns the text of the structure viewer: it reads from ' +
      'the cursor or, with params \"1\", from offset 0. The ' +
      'script language is described by script_help (paths in single quotes: in double quotes a ' +
      'backslash begins an escape like \\n); menu commands are called as !CMD.<name> ' +
      '<parameters> (topic actions). To save data use save or save_as, not a script. ' +
      'Dialogs that wait for an answer (INPUT, INPUTNUMBER, ASKOPENFILENAME, ' +
      'ASKSAVEFILENAME, ASKDIRECTORY, ASKFINDOPTIONS, SELECTEDITORFILE, GUISHOWMODAL, and ' +
      'the input boxes, file, folder and window choosers that menu commands use for missing ' +
      'parameters) are not shown: they count as Cancel (INPUT, INPUTNUMBER and the ASK... ' +
      'file and folder functions end the script or go to its ERRORHANDLER) and the result ' +
      'has a line DIALOG: ...; NODIALOGS() is 1 then. The forms of menu commands ' +
      'are not shown either, they count as Cancel too (the DIALOG line names the ' +
      'command), so always pass the values as parameters. While run_script runs, forms the ' +
      'user opens in Tiny Hexer are cancelled the same way. ' +
      'Steps outside the editor data ask the user in Tiny Hexer first: FILEOPEN with w or c ' +
      '(not the :: special files), FILEDELETE, FILESETPROP (not for ::browser), SHELL, ' +
      'REGWRITE, and the menu commands ' +
      'that save, close, reload, print, export, load or save options, write to files, drives or ' +
      'processes, or copy to the clipboard. Reading files (FILEOPEN with r, INCLUDE, menu ' +
      'commands), the registry, the clipboard, drives and processes asks as well, except files in ' +
      'folders the user has released for reading. With the root key HKEY_SETTINGS (values kept for ' +
      'scripts) REGREAD never asks and REGWRITE asks once in each run; each script file has its own values there, all scripts passed as text share theirs. HKEY_SHARED_SETTINGS\\<name> has values that scripts share: reading and changing them asks once in each run for each name. Network paths and calls of dll functions (DLLFUNC) are not available at all. Reading, ' +
      'computing and changing editor data never ask. The result lists every question with the answer of the ' +
      'user; a denied step ends the script with an error.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"file":{"type":"string","description":"Script file: full path or name from list_scripts"},' +
        '"script":{"type":"string","description":"Script text (instead of file)"},' +
        '"params":{"type":"string","description":"Parameters for the script (optional)"},' +
        '"editor":{"type":"integer","description":"Editor id to activate first (default: the active window)"}}}},' +
    '{"name":"check_script","description":"Compiles a Tiny Hexer script without running it ' +
      'and returns the errors with their lines: syntax, unknown commands, functions and ' +
      'variables, wrong numbers of parameters, options, menu commands (!CMD.<name>) that do ' +
      'not exist. The compiler stops at the first error. Errors that come only while a script ' +
      'runs are not found. Use it before run_script.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"file":{"type":"string","description":"Script file: full path or name from list_scripts"},' +
        '"script":{"type":"string","description":"Script text (instead of file)"}}}},' +
    '{"name":"script_help","description":"The help of the Tiny Hexer script language as text: ' +
      'overview, types, vars, op, expr, commands, funcs, guifuncs, directives, fileprops (FILEGETPROP and FILESETPROP), actions (the menu ' +
      'commands, called in a script as !CMD.<name> <parameters>). With find the ' +
      'whole entry of the function, command or directive with that name, otherwise the paragraphs ' +
      'that contain the word; funcs and commands without find are only a list of all names with one line each. Read it before writing a script for run_script ' +
      '(variables must be declared with var, e.g. \"var a dword\").",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"topic":{"type":"string","enum":["overview","types","vars","op","expr","commands",' +
          '"funcs","guifuncs","directives","fileprops","actions"],"description":"Help page (default overview); ' +
          'actions lists the menu commands a script calls with !CMD.<name> <parameters>"},' +
        '"find":{"type":"string","description":"Name of a function, command or directive, or a word (optional)"}}}},' +
    '{"name":"save","description":"Saves the changes of a file editor window to its file. ' +
      'Tiny Hexer asks the user first; the answer may be no.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"}}}},' +
    '{"name":"save_as","description":"Saves the data of an editor window (file, new data, ' +
      'drive or process memory) to a file; the window then shows that file. Tiny Hexer asks ' +
      'the user first and says whether an existing file would be overwritten; the answer may be no.",' +
      '"inputSchema":{"type":"object","required":["path"],"properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"},' +
        '"path":{"type":"string","description":"Full path of the new file"}}}},' +
    '{"name":"close","description":"Closes an editor window. With unsaved changes Tiny Hexer ' +
      'asks the user whether they may be lost; the answer may be no (save first with save or save_as).",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"editor":{"type":"integer","description":"Editor id (default: the active window)"}}}},' +
    '{"name":"read_log","description":"The newest entries of the log of Tiny Hexer (errors with ' +
      'their call stack, the decisions of the guard, LOGWRITE of scripts), oldest first. Only what ' +
      'the log levels of the user let through (default WARN and higher); secrets show as ***.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"count":{"type":"integer","description":"How many entries, 1..1000 (default 100)"},' +
        '"level":{"type":"string","enum":["TRACE","DEBUG","INFO","WARN","ERROR","FATAL"],' +
          '"description":"Only entries from this level on (default TRACE)"},' +
        '"category":{"type":"string","description":"Only this category and the ones below it, ' +
          'e.g. Mcp or Script.myscript (default all)"}}}}' +
    ']';

// a question of the ai guard, from the text of a script: one line, no control characters,
// not endless
function McpGuardText(const What: string): string;

implementation

function McpArgHas(Args: TJSONObject; const Name: string): Boolean;
begin
  Result := Assigned(Args) and Assigned(Args.Find(Name));
end;

// the argument when it has the wanted type, else nil
function McpArg(Args: TJSONObject; const Name: string; AType: TJSONtype): TJSONData;
begin
  Result := nil;
  if Args <> nil then
    Result := Args.Find(Name);
  if Assigned(Result) and (Result.JSONType <> AType) then
    Result := nil;
end;

function McpArgInt(Args: TJSONObject; const Name: string; Def: Int64): Int64;
var
  D: TJSONData;
begin
  Result := Def;
  D := McpArg(Args, Name, jtNumber);
  if Assigned(D) then
    Result := D.AsInt64;
end;

function McpArgStr(Args: TJSONObject; const Name, Def: string): string;
var
  D: TJSONData;
begin
  Result := Def;
  D := McpArg(Args, Name, jtString);
  if Assigned(D) then
    Result := D.AsString;
end;

function McpArgBool(Args: TJSONObject; const Name: string; Def: Boolean): Boolean;
var
  D: TJSONData;
begin
  Result := Def;
  D := McpArg(Args, Name, jtBoolean);
  if Assigned(D) then
    Result := D.AsBoolean;
end;

function McpHexToBytes(const S: string): TBytes;
var
  T: string;
  i, n: Integer;
begin
  Result := nil;
  T := StringReplace(S, '0x', ' ', [rfReplaceAll, rfIgnoreCase]);
  T := StringReplace(T, '$', ' ', [rfReplaceAll]);
  for i := 1 to Length(T) do
    if T[i] in [',', ';', '-', ':', #9, #10, #13] then
      T[i] := ' ';
  T := StringReplace(T, ' ', '', [rfReplaceAll]);
  if (T = '') or Odd(Length(T)) then
    raise Exception.Create('Hex bytes expected, an even number of hex digits: "' + S + '"');
  SetLength(Result, Length(T) div 2);
  for i := 0 to High(Result) do
  begin
    if not TryStrToInt('$' + Copy(T, 2 * i + 1, 2), n) then
      raise Exception.Create('Invalid hex digits: "' + Copy(T, 2 * i + 1, 2) + '"');
    Result[i] := n;
  end;
end;

function McpHexBytes(const Data: TBytes; const Sep: string): string;
const
  DIGITS: array[0..15] of Char = '0123456789ABCDEF';
var
  i, n, k: Integer;
begin
  Result := '';
  if Length(Data) = 0 then
    Exit;
  SetLength(Result, Length(Data) * 2 + High(Data) * Length(Sep));
  n := 1;
  for i := 0 to High(Data) do
  begin
    if i > 0 then
      for k := 1 to Length(Sep) do
      begin
        Result[n] := Sep[k];
        Inc(n);
      end;
    Result[n] := DIGITS[Data[i] shr 4];
    Result[n + 1] := DIGITS[Data[i] and 15];
    Inc(n, 2);
  end;
end;

function McpPrintable(const Data: TBytes): string;
var
  i: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data));
  for i := 0 to High(Data) do
    if Data[i] in [32..126] then
      Result[i + 1] := Chr(Data[i])
    else
      Result[i + 1] := '.';
end;

function McpHexDump(const Data: TBytes; StartOffset: Int64): string;
var
  SL: TStringList;
  Part: TBytes;
  Line: string;
  i, W: Integer;
begin
  // all lines of a dump have offsets of the same width, also across 4 GB
  W := Length(IntToHex(StartOffset + Length(Data) - 1, 1));
  if W < 8 then
    W := 8;
  SL := TStringList.Create;
  try
    i := 0;
    while i < Length(Data) do
    begin
      Part := Copy(Data, i, 16);
      Line := IntToHex(StartOffset + i, W) + '  ' + McpHexBytes(Part, ' ');
      SL.Add(Line + StringOfChar(' ', (16 - Length(Part)) * 3 + 2) + McpPrintable(Part));
      Inc(i, 16);
    end;
    Result := TrimRight(SL.Text);
  finally
    SL.Free;
  end;
end;

function McpHtmlToText(const Html: string): string;
var
  i, j: Integer;
  T, Tag, Name, Ent: string;
  InPre: Boolean;
  Code: Integer;

  procedure Lines(N: Integer);
  begin
    // end the line (N = 2: and leave an empty one)
    T := TrimRight(T);
    while N > 0 do
    begin
      T := T + #10;
      Dec(N);
    end;
  end;

begin
  T := '';
  InPre := False;
  i := 1;
  while i <= Length(Html) do
  begin
    if Html[i] = '<' then
    begin
      j := i;
      while (j <= Length(Html)) and (Html[j] <> '>') do
        Inc(j);
      Tag := LowerCase(Copy(Html, i + 1, j - i - 1));
      Name := Tag;
      if Pos(' ', Name) > 0 then
        Name := Copy(Name, 1, Pos(' ', Name) - 1);
      if (Name = 'pre') or (Name = '/pre') then
      begin
        InPre := Name = 'pre';
        Lines(2);
      end
      else if (Name = 'p') or (Name = '/p') or (Name = 'table') or (Name = '/table') or
        ((Name = 'div') and (Pos('class="scriptcmd"', Tag) > 0)) or
        (Name = 'ul') or (Name = '/ul') or (Name = 'ol') or (Name = '/ol') or
        ((Length(Name) = 2) and (Name[1] = 'h') and (Name[2] in ['1'..'6'])) or
        ((Length(Name) = 3) and (Copy(Name, 1, 2) = '/h') and (Name[3] in ['1'..'6'])) then
        Lines(2)
      else if (Name = 'br') or (Name = 'br/') or (Name = 'tr') or (Name = 'li') or
        (Name = 'div') or (Name = '/div') or (Name = 'dt') or (Name = 'dd') then
        Lines(1)
      else if ((Name = 'td') or (Name = 'th')) and (T <> '') and (T[Length(T)] <> #10) then
        T := TrimRight(T) + #9;
      i := j + 1;
    end
    else if Html[i] = '&' then
    begin
      j := i;
      while (j <= Length(Html)) and (Html[j] <> ';') and (j - i < 10) do
        Inc(j);
      Ent := LowerCase(Copy(Html, i + 1, j - i - 1));
      if Ent = 'nbsp' then T := T + ' '
      else if Ent = 'lt' then T := T + '<'
      else if Ent = 'gt' then T := T + '>'
      else if Ent = 'amp' then T := T + '&'
      else if Ent = 'quot' then T := T + '"'
      else if (Ent <> '') and (Ent[1] = '#') and (j <= Length(Html)) and (Html[j] = ';') then
        T := T + HtmlCodePointToUTF8(StrToInt64Def(
          StringReplace(Copy(Ent, 2, 9), 'x', '$', []), 32))
      else
      begin
        // the other named entities; their names are case sensitive
        Code := -1;
        if (j <= Length(Html)) and (Html[j] = ';') then
          Code := HtmlEntityCode(Copy(Html, i + 1, j - i - 1));
        if Code < 0 then
        begin
          // unknown or no entity at all: the text stays as it is
          T := T + '&';
          Inc(i);
          Continue;
        end;
        T := T + HtmlCodePointToUTF8(Code);
      end;
      if (j <= Length(Html)) and (Html[j] = ';') then
        i := j + 1
      else
        Inc(i);
    end
    else if (not InPre) and (Html[i] in [#9, #10, #13, ' ']) then
    begin
      // white space outside <pre> is one blank, as in a browser
      if (T <> '') and not (T[Length(T)] in [' ', #9, #10]) then
        T := T + ' ';
      Inc(i);
    end
    else
    begin
      if InPre and (Html[i] = #13) then
      begin
        // a CR alone is a line break as well
        if (i = Length(Html)) or (Html[i + 1] <> #10) then
          T := T + #10;
      end
      else
        T := T + Html[i];
      Inc(i);
    end;
  end;
  // no empty lines in a row, no spaces at the start or end of a line
  with TStringList.Create do
  try
    Text := T;
    for i := 0 to Count - 1 do
      Strings[i] := TrimRight(Strings[i]);
    for i := Count - 1 downto 1 do
      if (Strings[i] = '') and (Strings[i - 1] = '') then
        Delete(i);
    Result := Trim(Text);
  finally
    Free;
  end;
end;

// a paragraph with the word; of a long one (a table) only the lines with it
function MatchingPart(const Block, Term: string): string;
var
  L: TStringList;
  i: Integer;
begin
  L := TStringList.Create;
  try
    L.Text := Block;
    if L.Count <= 8 then
      Exit(TrimRight(Block));
    for i := L.Count - 1 downto 0 do
      if Pos(Term, LowerCase(L[i])) = 0 then
        L.Delete(i);
    Result := TrimRight(L.Text);
  finally
    L.Free;
  end;
end;

// the page without the links that open and close an entry in the browser
function WithoutMore(const Html: string): string;
begin
  Result := StringReplace(StringReplace(Html, '>more...</a>', '></a>', [rfReplaceAll]), '>less...</a>', '></a>',
    [rfReplaceAll]);
end;

// where the entry of a function, command or directive starts (its anchor) from From on; 0: no more
function NextHelpEntry(const Html: string; From: Integer; out Name: string): Integer;
const
  ENTRY = '<div class="scriptcmd'; // also scriptcmdnp, without parameters
  ANCHOR = '<a id="';
var
  p, q: Integer;
begin
  Result := 0;
  Name := '';
  p := PosEx(ENTRY, Html, From);
  while p > 0 do
  begin
    q := RPosEx(ANCHOR, Html, p);
    if (q >= From) and (Trim(Copy(Html, PosEx('</a>', Html, q) + 4, p - PosEx('</a>', Html, q) - 4)) = '') then
    begin
      Name := Copy(Html, q + Length(ANCHOR), PosEx('"', Html, q + Length(ANCHOR)) - q - Length(ANCHOR));
      Exit(q);
    end;
    p := PosEx(ENTRY, Html, p + 1);
  end;
end;

// the paragraphs of a part of a page with the word, below the signature and parameters of an entry
function MatchingBlocks(const Html, Term: string; IsEntry: Boolean): string;
var
  SL: TStringList;
  i: Integer;
  Block, Head: string;
begin
  Result := '';
  Head := '';
  Block := '';
  SL := TStringList.Create;
  try
    SL.Text := TrimLeft(McpHtmlToText(Html));
    if IsEntry then
      while (SL.Count > 0) and (Trim(SL[0]) <> '') do
      begin
        Head := Head + SL[0] + LineEnding;
        SL.Delete(0);
      end;
    for i := 0 to SL.Count do
      if (i = SL.Count) or (Trim(SL[i]) = '') then
      begin
        if Pos(Term, LowerCase(Block)) > 0 then
          Result := Result + MatchingPart(Block, Term) + LineEnding + LineEnding;
        Block := '';
      end
      else
        Block := Block + SL[i] + LineEnding;
    if (Head <> '') and ((Result <> '') or (Pos(Term, LowerCase(Head)) > 0)) then
      Result := Head + LineEnding + Result;
  finally
    SL.Free;
  end;
end;

// the signature of an entry and the first sentence of its text
function EntryLine(const Html: string): string;
var
  T: string;
  i, p: Integer;
begin
  T := Trim(McpHtmlToText(Html));
  p := Pos(LineEnding, T + LineEnding);
  Result := Copy(T, 1, p - 1);
  p := Pos('<div class="scrtxt">', Html);
  if p = 0 then
    Exit;
  T := TrimLeft(McpHtmlToText(Copy(Html, p, MaxInt)));
  T := Copy(T, 1, Pos(LineEnding, T + LineEnding) - 1);
  i := Pos('. ', T);
  if i > 0 then
    SetLength(T, i);
  if T <> '' then
    Result := Result + LineEnding + '  ' + T;
end;

function McpHelpPage(const Html: string): string;
const
  LONG_PAGE = 80000;
var
  Page, Name, NextName: string;
  p, Next: Integer;
begin
  Page := WithoutMore(Html);
  Result := '';
  if Length(Page) > LONG_PAGE then
  begin
    p := NextHelpEntry(Page, 1, Name);
    while p > 0 do
    begin
      Next := NextHelpEntry(Page, PosEx('</a>', Page, p), NextName);
      if Next = 0 then
        Result := Result + EntryLine(Copy(Page, p, MaxInt)) + LineEnding
      else
        Result := Result + EntryLine(Copy(Page, p, Next - p)) + LineEnding;
      p := Next;
    end;
  end;
  if Result = '' then
    Exit(McpHtmlToText(Page));
  Result := 'The whole page is long, this is its list. Call script_help with find and a name for the whole entry, ' +
    'or with a word.' + LineEnding + LineEnding + TrimRight(Result);
end;

function McpHelpFind(const Html, Term: string): string;
var
  Page: string;
  p, Next: Integer;
  Look, Entry, Name, NextName, Part, Found, Whole, Others: string;
begin
  Look := LowerCase(Trim(Term));
  if EndsStr('()', Look) then
    SetLength(Look, Length(Look) - 2);
  // "TEXTPOS()" and "OPTION TITLE" mean the entry too
  Entry := Look;
  if Pos('(', Entry) > 0 then
    Entry := Trim(Copy(Entry, 1, Pos('(', Entry) - 1));
  if StartsStr('option ', Entry) then
    Entry := Trim(Copy(Entry, 8, MaxInt));
  Result := '';
  Whole := '';
  Others := '';
  Name := '';
  p := 1;
  Page := WithoutMore(Html);
  repeat
    Next := NextHelpEntry(Page, p, NextName);
    if Next = 0 then
      Part := Copy(Page, p, MaxInt)
    else
      Part := Copy(Page, p, Next - p);
    if (Name <> '') and (LowerCase(Name) = Entry) then
      Whole := Trim(McpHtmlToText(Part))
    else
    begin
      Found := MatchingBlocks(Part, Look, Name <> '');
      Result := Result + Found;
      if (Found <> '') and (Name <> '') then
        Others := Others + ', ' + UpperCase(Name);
    end;
    Name := NextName;
    // on behind the anchor
    if Next > 0 then
      p := PosEx('</a>', Page, Next);
  until Next = 0;
  if Whole = '' then
    Exit(TrimRight(Result));
  Result := Whole;
  if Others <> '' then
    Result := Result + LineEnding + LineEnding + 'Also named in: ' + Copy(Others, 3, MaxInt);
end;

// the text comes from the script: one line, no control characters, not endless
function McpGuardText(const What: string): string;
var
  i, n: Integer;
begin
  Result := What;
  for i := 1 to Length(Result) do
    if Result[i] < ' ' then
      Result[i] := ' ';
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  if Length(Result) > MCP_GUARD_MAX_TEXT then
  begin
    // not inside a character of several bytes
    n := MCP_GUARD_MAX_TEXT;
    while (n > 0) and ((Ord(Result[n + 1]) and $C0) = $80) do
      Dec(n);
    Result := Copy(Result, 1, n) + ' ... (' + IntToStr(Length(What)) + ' bytes)';
  end;
end;

end.
