(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ checking scripts without running them (uScriptCheck) }
unit tcScriptCheck;

{$mode delphi}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uScriptCheck;

type
  TTestScriptCheck = class(TTestCase)
  private
    FDir: string;
    function Write(const Name, Text: string): string;
    // the problems of a text have the lines Lines, the first one contains Part
    procedure Bad(const Text, Part: string; const Lines: array of Integer);
    procedure Good(const Text: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure GoodScripts;
    procedure ProgramFunctions;
    procedure CompilerErrors;
    procedure Options;
    procedure Commands;
    procedure NamesIgnoreCase;
    procedure ErrorInInclude;
    procedure MissingFiles;
    procedure AsText;
    procedure FunctionsInTheHelp;
    procedure CommandsInTheHelp;
  end;

implementation

uses
  FileUtil, StrUtils, uModules, uAllModules, uCmdMenu;

procedure TTestScriptCheck.SetUp;
begin
  Modules.Start;
  FDir := IncludeTrailingPathDelimiter(GetTempFileName(GetTempDir(False), 'thchk'));
  DeleteFile(ExcludeTrailingPathDelimiter(FDir));
  ForceDirectories(FDir);
end;

procedure TTestScriptCheck.TearDown;
begin
  DeleteDirectory(FDir, False);
end;

function TTestScriptCheck.Write(const Name, Text: string): string;
begin
  Result := FDir + Name;
  with TFileStream.Create(Result, fmCreate) do
  try
    if Text <> '' then
      WriteBuffer(Text[1], Length(Text));
  finally
    Free;
  end;
end;

procedure TTestScriptCheck.Bad(const Text, Part: string; const Lines: array of Integer);
var
  P: TScriptProblems;
  i: Integer;
begin
  P := CheckScriptText(Text);
  AssertEquals(Text, Length(Lines), Length(P));
  for i := 0 to High(Lines) do
  begin
    AssertEquals(Text, Lines[i], P[i].Line);
    AssertEquals(Text, '', P[i].FileName);
  end;
  AssertTrue(Text + ': ' + P[0].Text, Pos(LowerCase(Part), LowerCase(P[0].Text)) > 0);
end;

procedure TTestScriptCheck.Good(const Text: string);
begin
  AssertEquals(Text, '', ScriptProblemsText(CheckScriptText(Text)));
end;

procedure TTestScriptCheck.GoodScripts;
begin
  Good('msgbox "a"');
  Good('var a longword'#10'a = 1'#10'inc a, 2');
  // nothing runs
  Good('error "never"');
end;

procedure TTestScriptCheck.ProgramFunctions;
begin
  // of the main window and of modules
  Good('msgbox currentfile'#10'currentfile = "x"');
  Good('currentwindow = windows(0)'#10'msgbox windowtitle(currentwindow)');
  Good('var a longword'#10'a = file_count + abs(-3) + odd(3)');
  Good('msgbox filechecksum("a", "MD5")');
  Bad('msgbox inputnumber(1, 2, 3, 4)', 'inputnumber', [1]);
end;

procedure TTestScriptCheck.CompilerErrors;
begin
  Bad('msgbox "a"'#10'nonsense 1, 2', 'nonsense', [2]);
  Bad(#10#10'msgbox nofunction(1)', 'nofunction', [3]);
  Bad('msgbox', 'msgbox', [1]);
  Bad('msgbox novariable', 'novariable', [1]);
  Bad('goto nowhere', 'nowhere', [1]);
  // the compiler ends at the first one
  Bad('nonsense1'#10'nonsense2', 'nonsense1', [1]);
end;

procedure TTestScriptCheck.Options;
begin
  Good('option title, "a"'#10'option event, "open"');
  Bad('option event, "nothing"', 'invalid option', [1]);
  Bad('option nothing, "a"', 'nothing', [1]);
end;

procedure TTestScriptCheck.Commands;
begin
  Good('!CMD.FileOpen "a"'#10'!cmd.editselectall');
  // the function; only the name is checked, and only a constant
  Good('var w longword'#10'w = extern("CMD.FileOpen", "CMD.Nothing")');
  Good('var w longword, t text'#10't = "x"'#10'w = extern(t, "CMD.Nothing", -abs(1 + 2), "CMD.No")');
  Bad('var w longword'#10'w = extern("CMD.FileOpne", -abs(1 + 2), dec(3))', 'FileOpne', [2]);
  Bad('!CMD.FileOpen "a"'#10'!CMD.FileOpne "a"'#10#10'!CMD.Nothing', 'FileOpne', [2, 4]);
  Bad('!Something', 'Something', [1]);
  // the elements of forms, also in lower case
  Good('guicreate("static", "window.a", "CAPTION", "LABEL")'#10'msgbox filechecksum("nothing", "MD5")');
  Good('var k text'#10'k = "LABEL"'#10'GUICREATE(k, "window.a")');
  Bad('GUICREATE("FORM", "a")'#10'GUICREATE("LABEL", "a.b", "CAPTION", dec(3))', '"LABEL"', [2]);
  // only known when it runs
  Good('var a text'#10'a = "CMD.Nothing"'#10'extern a');
  // an entry that a script makes may exist
  Good('!CMD.ToolsScripts_My_script');
  Good('!CMD.ScriptWindow_My_window_0000');
end;

// constants, commands and functions are looked up in tables of their names
procedure TTestScriptCheck.NamesIgnoreCase;
begin
  Good('def Ten 10'#10'var a longword'#10'a = TEN + ten'#10'InC a, tEn');
  // a constant made of another one
  Good('def ONE 1'#10'def TWO one + One'#10'var a longword'#10'a = two');
  // not inside of a text, and not as a part of a longer name
  Good('def A 1'#10'var ab text'#10'ab = "A"'#10'ab = TextCopy(ab, a, A)');
  Good('MsgBox currentFILE');
  Bad('def Ten 10'#10'def TEN 11', 'ten', [2]);
  // commands, functions of the language and of the program, data types
  Bad('def MsgBox 1', 'reserved', [1]);
  Bad('def textLen 1', 'reserved', [1]);
  Bad('def CurrentFile 1', 'reserved', [1]);
  Bad('def longWord 1', 'reserved', [1]);
  Bad('var endIf text', 'reserved', [1]);
end;

procedure TTestScriptCheck.ErrorInInclude;
var
  P: TScriptProblems;
  Main, Part: string;
begin
  Part := Write('part.ths', 'var a longword'#13#10'a = nothing');
  Main := Write('main.ths', 'msgbox "a"'#13#10#13#10'include ''part.ths'''#13#10'msgbox "b"');
  P := CheckScriptFile(Main);
  AssertEquals(1, Length(P));
  AssertTrue(P[0].FileName, SameText(Part, P[0].FileName));
  AssertEquals(2, P[0].Line);
  // errors before compiling have the file, too
  Write('part.ths', 'var a text'#13#10'a = <<'#13#10'text');
  P := CheckScriptFile(Main);
  AssertEquals(1, Length(P));
  AssertTrue(P[0].FileName, SameText(Part, P[0].FileName));
  AssertEquals(2, P[0].Line);
  // and after the include it is the script again
  Write('part.ths', 'var a longword');
  Main := Write('main.ths', 'include ''part.ths'''#13#10'include ''missing.ths''');
  P := CheckScriptFile(Main);
  AssertEquals(1, Length(P));
  AssertTrue(P[0].FileName, SameText(Main, P[0].FileName));
  AssertEquals(2, P[0].Line);
end;

procedure TTestScriptCheck.MissingFiles;
var
  P: TScriptProblems;
begin
  P := CheckScriptFile(FDir + 'none.ths');
  AssertEquals(1, Length(P));
  AssertEquals(FDir + 'none.ths', P[0].FileName);
  AssertEquals(0, P[0].Line);
end;

procedure TTestScriptCheck.AsText;
var
  P: TScriptProblems;
begin
  P := nil;
  SetLength(P, 3);
  P[0].Line := 3;
  P[0].Text := 'a';
  P[1].FileName := 'x.ths';
  P[1].Line := 4;
  P[1].Text := 'b';
  P[2].FileName := 'x.ths';
  P[2].Text := 'c';
  AssertEquals('Line 3: a'#13#10'x.ths(4): b'#13#10'x.ths: c', ScriptProblemsText(P));
end;

function HelpDir: string;
begin
  Result := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..\..\help\');
end;

function FileText(const AName: string): string;
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    F.ReadBuffer(Result[1], F.Size);
  finally
    F.Free;
  end;
end;

// without tags, comments and entities
function PlainText(const S: string): string;
var
  i, n: Integer;
begin
  Result := '';
  i := 1;
  while i <= Length(S) do
  begin
    n := 0;
    if Copy(S, i, 4) = '<!--' then
      n := PosEx('-->', S, i) + 2
    else if S[i] = '<' then
      n := PosEx('>', S, i);
    if n > i then
      i := n + 1
    else
    begin
      Result := Result + S[i];
      Inc(i);
    end;
  end;
  Result := StringReplace(Result, '&nbsp;', ' ', [rfReplaceAll]);
  Result := StringReplace(Result, '&quot;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  Result := StringReplace(Result, '&lt;', '<', [rfReplaceAll]);
end;

// the pages about scripts
function ScriptPages: TStringList;
var
  R: TSearchRec;
begin
  Result := TStringList.Create;
  if SysUtils.FindFirst(HelpDir + 'script_*.html', faAnyFile, R) = 0 then
  try
    repeat
      Result.Add(R.Name);
    until SysUtils.FindNext(R) <> 0;
  finally
    SysUtils.FindClose(R);
  end;
end;

{ every NAME( in the text and in the samples is a function of the scripts, or is
  declared on this page }
procedure TTestScriptCheck.FunctionsInTheHelp;
const
  LETTERS = ['A'..'Z', 'a'..'z', '0'..'9', '_'];
var
  Pages, Names: TStringList;
  Page, Text, Name, Bad: string;
  i, k, Known: Integer;

  function Declared: Boolean;
  var
    S: string;
  begin
    Result := False;
    for S in TStringArray.Create('dllfunc ', 'local ', '@@', 'call ') do
      if Pos(S + LowerCase(Name), LowerCase(Text)) > 0 then
        Result := True;
  end;

  // the compiler says so
  function Unknown: Boolean;
  begin
    Result := Pos('unknown function', LowerCase(ScriptProblemsText(CheckScriptText('var zz text'#10'zz = ' +
      Name + '(1)')))) > 0;
  end;

begin
  Name := 'nofunction';
  AssertTrue('the check finds it', Unknown);
  Name := 'guisetprop';
  AssertFalse('and knows the modules', Unknown);
  Bad := '';
  Known := 0;
  Pages := ScriptPages;
  Names := TStringList.Create;
  try
    AssertTrue('pages', Pages.Count > 8);
    for Page in Pages do
    begin
      Text := PlainText(FileText(HelpDir + Page));
      Names.Clear;
      for i := 2 to Length(Text) do
        if (Text[i] = '(') and (Text[i - 1] in LETTERS) then
        begin
          k := i - 1;
          while (k > 1) and (Text[k - 1] in LETTERS) do
            Dec(k);
          Name := Copy(Text, k, i - k);
          if (Name[1] in ['0'..'9']) or ((k > 1) and (Text[k - 1] in ['.', '~', '@', '\'])) or
            (Names.IndexOf(Name) >= 0) or (Copy(Text, i, 3) = '(s)') then
            Continue;
          Names.Add(Name);
          if Declared then
            Continue;
          if Unknown then
            Bad := Bad + Page + ': ' + Name + LineEnding
          else
            Inc(Known);
        end;
    end;
  finally
    Names.Free;
    Pages.Free;
  end;
  AssertTrue('names: ' + IntToStr(Known), Known > 150);
  AssertEquals('', Trim(Bad));
end;

{ every heading of the page about commands is one }
procedure TTestScriptCheck.CommandsInTheHelp;
var
  Text, Name, Bad: string;
  i, k, n: Integer;
begin
  AssertTrue('the check finds it', Pos('unknown command',
    LowerCase(ScriptProblemsText(CheckScriptText('nocommand')))) > 0);
  Text := FileText(HelpDir + 'script_commands.html');
  Bad := '';
  n := 0;
  i := PosEx('<!--L02', Text, 1);
  while i > 0 do
  begin
    i := PosEx('-->', Text, i) + 3;
    k := i;
    while Text[k] in ['A'..'Z', '0'..'9', '_'] do
      Inc(k);
    Name := Copy(Text, i, k - i);
    if Name <> '' then
    begin
      Inc(n);
      // INCLUDE and REQUIRE are read before the compiler
      if (Name <> 'INCLUDE') and (Name <> 'REQUIRE') and
        (Pos('unknown command', LowerCase(ScriptProblemsText(CheckScriptText(Name)))) > 0) then
        Bad := Bad + Name + ' ';
    end;
    i := PosEx('<!--L02', Text, i);
  end;
  AssertTrue('headings: ' + IntToStr(n), n > 40);
  AssertEquals('', Bad);
end;

initialization
  RegisterTest(TTestScriptCheck);
end.
