(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the questions to the user for an ai tool (uMcpGuard): the rules
  of the guard and their log lines, with a fake instead of the dialog }
unit tcMcpGuard;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, uMcpGuard, uMcpConnection, uCmdEffect, uCmdCatalog,
  uPermit, uRun, uProtected, THFileGate;

type
  TTestMcpGuard = class(TTestCase)
  private
    FOldAsk: TMcpAsk;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Allow;
    procedure Deny;
    procedure QuestionLimit;
    procedure TextIsOneLine;
    procedure NoDialogDenies;
    procedure FolderOnlyIfOffered;
    procedure ExistingFile;
    procedure NoQuestionFromAnEvent;
  end;

  // "Allow for this folder until disconnected"
  TTestMcpFolder = class(TTestCase)
  private
    FOldAsk: TMcpAsk;
    FOldPermit: TPermitAsk;
    FDir: string;
    procedure Work(const AConnection: string);
    procedure Rest;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ReadsTheFolder;
    procedure WritesApart;
    procedure OtherConnection;
    procedure Disconnected;
    procedure WithoutConnection;
    procedure NothingButFiles;
    procedure SeveralFolders;
    procedure RealFolder;
    procedure ScriptsOfTheAi;
    procedure NotOnAnEvent;
    procedure OwnFoldersNever;
    procedure TheQuestion;
    procedure ClientNames;
    procedure UnknownIds;
    procedure NotTooMany;
  end;

implementation

var
  Answer: TMcpAnswer;
  Calls: Integer;
  LastTitle, LastText, Said: string;
  LastOfferAll: Boolean;

function FakeAsk(const ATitle, AText: string; OfferAll: Boolean): TMcpAnswer;
begin
  Inc(Calls);
  LastTitle := ATitle;
  LastText := AText;
  LastOfferAll := OfferAll;
  Result := Answer;
end;

procedure TTestMcpGuard.SetUp;
begin
  FOldAsk := McpAskUser;
  McpAskUser := FakeAsk;
  Answer := maDeny;
  Calls := 0;
  LastTitle := '';
  LastText := '';
  LastOfferAll := False;
end;

procedure TTestMcpGuard.TearDown;
begin
  McpGuardEnd;
  McpAskUser := FOldAsk;
end;

procedure TTestMcpGuard.Allow;
begin
  McpGuardBegin;
  Answer := maAllow;
  AssertTrue(McpScriptGuard('title', 'text', 'Write to the file x', False, Said) = maAllow);
  AssertEquals('asked', 1, Calls);
  AssertEquals('title', LastTitle);
  AssertEquals('text', LastText);
  AssertFalse('no folder', LastOfferAll);
  AssertEquals('log', 'Write to the file x: allowed by the user', McpGuardEnd);
end;

procedure TTestMcpGuard.Deny;
begin
  McpGuardBegin;
  Answer := maDeny;
  AssertTrue(McpScriptGuard('', 'x', 'x', False, Said) = maDeny);
  AssertEquals('for the log', 'denied by the user', Said);
  AssertEquals('log', 'x: denied by the user', McpGuardEnd);
end;

procedure TTestMcpGuard.QuestionLimit;
var
  i: Integer;
  L: TStringList;
begin
  McpGuardBegin;
  Answer := maAllow;
  for i := 1 to MCP_GUARD_MAX_QUESTIONS do
    AssertTrue('question ' + IntToStr(i), McpScriptGuard('', 'x', 'x', False, Said) = maAllow);
  AssertTrue('one more', McpScriptGuard('', 'x', 'x', False, Said) = maDeny);
  AssertEquals('not asked', MCP_GUARD_MAX_QUESTIONS, Calls);
  L := TStringList.Create;
  try
    L.Text := McpGuardEnd;
    AssertEquals('lines', MCP_GUARD_MAX_QUESTIONS + 1, L.Count);
    AssertEquals('x: denied without asking (more than 30 questions for this script)',
      L[L.Count - 1]);
  finally
    L.Free;
  end;
end;

// the text of the script goes through McpGuardText
procedure TTestMcpGuard.TextIsOneLine;
begin
  McpGuardBegin;
  PushActor(akAi);
  try
    McpPermitAsk(CurrentActor, 'a'#13#10'b', nil, Said);
  finally
    PopActor;
  end;
  AssertEquals('a b', LastText);
  AssertEquals('a b: denied by the user', McpGuardEnd);
end;

procedure TTestMcpGuard.NoDialogDenies;
begin
  McpAskUser := nil;
  McpGuardBegin;
  AssertTrue('guard', McpScriptGuard('', 'x', 'x', True, Said) = maDeny);
end;

// a dialog that answers what was not on offer
procedure TTestMcpGuard.FolderOnlyIfOffered;
begin
  McpGuardBegin(False);
  Answer := maAllowFolder;
  AssertTrue('offered', McpScriptGuard('', 'x', 'x', True, Said) = maAllowFolder);
  AssertTrue('offered', LastOfferAll);
  AssertEquals('allowed by the user, and this folder until disconnected', Said);
  AssertTrue('not offered', McpScriptGuard('', 'x', 'x', False, Said) = maDeny);
  Answer := maAllowAll;
  AssertTrue('of a script', McpScriptGuard('', 'x', 'x', True, Said) = maDeny);
end;

procedure TTestMcpGuard.ExistingFile;
var
  C: TCmdCalls;
begin
  McpGuardBegin;
  PushActor(akAi);
  try
    C := CmdCall(ceFileWrite, ParamStr(0));
    McpPermitAsk(CurrentActor, 'x', C, Said);
    AssertTrue(LastText, Pos('This file exists and will be changed.', LastText) > 0);
    C := CmdCall(ceFileWrite, ParamStr(0), ParamStr(0) + '.bak');
    McpPermitAsk(CurrentActor, 'x', C, Said);
    AssertTrue(LastText, Pos('changed (backup ' + ExtractFileName(ParamStr(0)) +
      '.bak).', LastText) > 0);
    // no backup of a file that is not there
    C := CmdCall(ceFileWrite, ParamStr(0) + '.none', ParamStr(0) + '.none.bak');
    McpPermitAsk(CurrentActor, 'x', C, Said);
  finally
    PopActor;
  end;
  AssertEquals('x', LastText);
  AssertEquals('An AI tool (with a script) wants to act outside the editor.', LastTitle);
  AssertEquals('log', 'x: denied by the user' + LineEnding + 'x: denied by the user' + LineEnding +
    'x: denied by the user', McpGuardEnd);
end;

// a module that reacts to an event of an ai tool is refused at once; if it
// starts an ai tool itself (cannot happen today), that one may ask again
procedure TTestMcpGuard.NoQuestionFromAnEvent;
begin
  Answer := maAllow;
  McpGuardBegin;
  PushActor(akAi);
  PushActor(akModule, [rfEvent]);
  PushActor(akOwnScript);
  try
    AssertTrue('refused', McpScriptGuard('', 'x', 'x', False, Said) = maDeny);
    AssertEquals('not asked', 0, Calls);
    PushActor(akAi);
    AssertTrue('asked', McpScriptGuard('', 'x', 'x', False, Said) = maAllow);
  finally
    PopActors(0);
  end;
  AssertTrue('in the answer', Pos('denied without asking', McpGuardEnd) > 0);
end;

{ TTestMcpFolder }

const
  ID_A = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  ID_B = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

// a tool call of this connection begins
procedure TTestMcpFolder.Work(const AConnection: string);
begin
  Rest;
  McpGuardBegin(False);
  RunBegin(akAi, 'open_file');
  SetActorConnection(AConnection);
end;

procedure TTestMcpFolder.Rest;
begin
  while ProgramBusy do
    RunEnd(ActorDepth - 1);
  PopActors(0);
  McpGuardEnd;
end;

procedure TTestMcpFolder.SetUp;
begin
  FOldAsk := McpAskUser;
  FOldPermit := PermitAsk;
  McpAskUser := FakeAsk;
  PermitAsk := McpPermitAsk;
  Answer := maAllowFolder;
  Calls := 0;
  FDir := IncludeTrailingPathDelimiter(RealFileName(GetTempDir, True)) + 'thunit-folder\';
  ForceDirectories(FDir + 'sub');
  ForceDirectories(FDir + 'other');
  McpConnect(ID_A, 'Antigravity');
  McpConnect(ID_B, 'Second');
  Work(ID_A);
end;

procedure TTestMcpFolder.TearDown;
begin
  Rest;
  McpDisconnect(ID_A);
  McpDisconnect(ID_B);
  McpAskUser := FOldAsk;
  PermitAsk := FOldPermit;
  RemoveDir(FDir + 'link');
  RemoveDir(FDir + 'sub');
  RemoveDir(FDir + 'other');
  RemoveDir(FDir);
end;

procedure TTestMcpFolder.ReadsTheFolder;
begin
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  AssertEquals(1, Calls);
  AssertTrue('offered', LastOfferAll);
  Answer := maDeny;
  // the next tool call
  Work(ID_A);
  AssertTrue('the same file', Permit(ceFileRead, FDir + 'a'));
  AssertTrue('another one', Permit(ceFileRead, FDir + 'b'));
  AssertTrue('written differently', Permit(ceFileRead, UpperCase(FDir) + 'sub\..\B'));
  AssertTrue('the list of its files', Permit(ceFileRead, FDir));
  AssertEquals('not asked', 1, Calls);
  AssertFalse('below', Permit(ceFileRead, FDir + 'sub\a'));
  AssertFalse('above', Permit(ceFileRead, ExtractFilePath(ExcludeTrailingPathDelimiter(FDir)) + 'a'));
  AssertFalse('beside', Permit(ceFileRead, ExcludeTrailingPathDelimiter(FDir) + '2\a'));
  AssertFalse('a stream', Permit(ceFileRead, FDir + 'a:b'));
  AssertFalse('not offered', LastOfferAll);
  AssertEquals('asked each time', 5, Calls);
end;

procedure TTestMcpFolder.WritesApart;
begin
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  Answer := maAllow;
  AssertTrue(Permit(ceFileWrite, FDir + 'a'));
  AssertEquals('asked for writing', 2, Calls);
  Work(ID_A);
  Answer := maAllowFolder;
  AssertTrue(Permit(ceFileWrite, FDir + 'a'));
  AssertEquals('allow is for once', 3, Calls);
  Work(ID_A);
  Answer := maDeny;
  AssertTrue(Permit(ceFileWrite, FDir + 'b'));
  AssertTrue(Permit(ceFileRead, FDir + 'b'));
  AssertEquals(3, Calls);
  AssertFalse('deletes', Permit(ceFileDelete, FDir + 'b'));
  AssertFalse('not offered', LastOfferAll);
  AssertFalse('creates a folder', Permit(ceFileWrite, FDir + 'new\'));
  AssertFalse('not offered', LastOfferAll);
  AssertEquals(5, Calls);
end;

procedure TTestMcpFolder.OtherConnection;
begin
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  Answer := maDeny;
  Work(ID_B);
  AssertFalse(Permit(ceFileRead, FDir + 'a'));
  Work('');
  AssertFalse(Permit(ceFileRead, FDir + 'a'));
  Work(ID_A);
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  AssertEquals(3, Calls);
end;

procedure TTestMcpFolder.Disconnected;
begin
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  McpDisconnect(ID_A);
  Answer := maDeny;
  Work(McpConnection(ID_A));
  AssertFalse('disconnected', Permit(ceFileRead, FDir + 'a'));
  Answer := maAllowFolder;
  Work(ID_B);
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  McpForgetFolders;
  Answer := maDeny;
  Work(ID_B);
  AssertFalse('the server has stopped', Permit(ceFileRead, FDir + 'a'));
end;

// a client that sends no id
procedure TTestMcpFolder.WithoutConnection;
begin
  Work('');
  AssertFalse(Permit(ceFileRead, FDir + 'a'));
  AssertFalse('not offered', LastOfferAll);
  Answer := maAllow;
  AssertTrue(Permit(ceFileRead, FDir + 'b'));
  AssertEquals('An AI tool wants to read a file "' + FDir + 'b"', LastText);
end;

procedure TTestMcpFolder.NothingButFiles;

  procedure Never(AEffect: TCmdEffect; const ATarget: string);
  begin
    LastOfferAll := False;
    AssertFalse(CMD_EFFECT_NAMES[AEffect], Permit(AEffect, ATarget));
    AssertFalse(CMD_EFFECT_NAMES[AEffect], LastOfferAll);
  end;

begin
  Never(ceRunProgram, FDir + 'a.exe');
  Never(ceLoadDll, FDir + 'a.dll');
  Never(ceRegRead, 'HKEY_CURRENT_USER\x');
  Never(ceClipRead, '');
  Never(ceDriveRead, 'C:');
  Never(ceFileRead, '');
  Never(ceFileRead, '\\server\share\a');
end;

procedure TTestMcpFolder.SeveralFolders;
var
  C: TCmdCalls;
begin
  SetLength(C, 2);
  C[0] := CmdCall(ceFileRead, FDir + 'a')[0];
  C[1] := CmdCall(ceFileWrite, FDir + 'sub\a')[0];
  Answer := maAllow;
  PermitStep('x', C);
  AssertFalse('two folders', LastOfferAll);
  C[1] := CmdCall(ceFileDelete, FDir + 'b')[0];
  PermitStep('x', C);
  AssertFalse('something else', LastOfferAll);
  C[1] := CmdCall(ceFileWrite, FDir + 'b')[0];
  Answer := maAllowFolder;
  PermitStep('x', C);
  AssertTrue('one folder', LastOfferAll);
  Answer := maDeny;
  AssertTrue(Permit(ceFileRead, FDir + 'c'));
  AssertTrue(Permit(ceFileWrite, FDir + 'c'));
  AssertEquals(3, Calls);
end;

// a link in the folder leads out of it
procedure TTestMcpFolder.RealFolder;
begin
  ExecuteProcess(SysUtils.GetEnvironmentVariable('COMSPEC'), '/c mklink /J "' + FDir + 'link" "' + FDir + 'other" >nul');
  AssertTrue('link', DirectoryExists(FDir + 'link'));
  AssertTrue(Permit(ceFileRead, FDir + 'link\a'));
  AssertTrue('names the real one: ' + LastText, Pos('"' + FDir + 'other\"', LastText) > 0);
  Answer := maDeny;
  AssertTrue(Permit(ceFileRead, FDir + 'other\a'));
  AssertFalse(Permit(ceFileRead, FDir + 'a'));
end;

// also what a script leaves behind belongs to the connection
procedure TTestMcpFolder.ScriptsOfTheAi;
var
  Later: TActors;
begin
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  Answer := maDeny;
  RunBegin(akAi, 'x.ths');
  RunBegin(akOwnScript, 'y.ths');
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  Later := CurrentActors;
  Work(ID_B);
  RunAgainBegin(Later);
  AssertFalse('within a call of another one', Permit(ceFileRead, FDir + 'a'));
  Rest;
  RunAgainBegin(Later);
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  McpDisconnect(ID_A);
  AssertFalse(Permit(ceFileRead, FDir + 'b'));
end;

procedure TTestMcpFolder.NotOnAnEvent;
begin
  AssertTrue(Permit(ceFileRead, FDir + 'a'));
  PushActor(akModule, [rfEvent]);
  AssertFalse(Permit(ceFileRead, FDir + 'a'));
  AssertEquals(1, Calls);
end;

procedure TTestMcpFolder.OwnFoldersNever;
begin
  ProtectFolder(FDir + 'sub', prProgram);
  try
    AssertFalse(Permit(ceFileWrite, FDir + 'sub\a'));
    AssertEquals('denied without a question', 0, Calls);
    AssertEquals('', PermitFolder(CmdCall(ceFileWrite, FDir + 'sub\a')[0]));
  finally
    UnprotectFolder(FDir + 'sub');
  end;
end;

procedure TTestMcpFolder.TheQuestion;
begin
  Permit(ceFileRead, FDir + 'a');
  AssertEquals('', LastTitle);
  AssertEquals('Antigravity wants to read a file "' + FDir + 'a"' + LineEnding + LineEnding +
    'With "Allow for this folder until disconnected" it and its scripts may read all files in "' + FDir +
    '" without asking, but not in the folders below, until it disconnects or Tiny Hexer ends.', LastText);
  Permit(ceFileWrite, FDir + 'a');
  AssertTrue(LastText, Pos('it and its scripts may write files, also existing ones, in "', LastText) > 0);
  AssertEquals('Read a file "' + FDir + 'a": allowed by the user, and this folder until disconnected' +
    LineEnding + 'Write a file "' + FDir + 'a": allowed by the user, and this folder until disconnected',
    McpGuardEnd);
end;

procedure TTestMcpFolder.ClientNames;
var
  S: string;
  i: Integer;
begin
  AssertEquals('Antigravity', McpClientName(ID_A));
  AssertEquals('An AI tool', McpClientName(''));
  McpConnect(ID_B, 'a'#13#10'b');
  AssertEquals('a b', McpClientName(ID_B));
  McpConnect(ID_B, ' '#13);
  AssertEquals('An AI tool', McpClientName(ID_B));
  S := 'x';
  for i := 1 to 100 do
    S := S + 'ä';
  McpConnect(ID_B, S);
  S := McpClientName(ID_B);
  AssertTrue(S, Length(S) <= 63);
  AssertEquals('whole characters', 0, (Length(S) - 4) mod 2);
end;

procedure TTestMcpFolder.UnknownIds;
begin
  AssertEquals('', McpConnection(''));
  AssertEquals('', McpConnection('abc'));
  AssertEquals('', McpConnection(UpperCase(ID_A)));
  McpDisconnect(ID_B);
  // Tiny Hexer has been started again
  AssertEquals(ID_B, McpConnection(ID_B));
  AssertEquals('An AI tool', McpClientName(ID_B));
end;

procedure TTestMcpFolder.NotTooMany;
var
  i: Integer;
begin
  for i := 1 to MCP_MAX_CONNECTIONS - 1 do
  begin
    McpConnect(LowerCase(IntToHex(i, 48)), 'x');
    // used all the time
    McpConnection(ID_A);
  end;
  AssertEquals('Antigravity', McpClientName(ID_A));
  AssertEquals('the oldest one is gone', 'An AI tool', McpClientName(ID_B));
  for i := 1 to MCP_MAX_CONNECTIONS - 1 do
    McpDisconnect(LowerCase(IntToHex(i, 48)));
end;

initialization
  RegisterTest(TTestMcpGuard);
  RegisterTest(TTestMcpFolder);
end.
