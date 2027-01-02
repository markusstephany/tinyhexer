(*
  Tiny Hexer - unit tests: what scripts and ai tools may not change
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit tcProtected;

{$mode objfpc}{$H+}

interface

uses
  Windows, Classes, SysUtils, fpcunit, testregistry, uCmdEffect, uCmdCatalog, uPermit, uProtected;

type
  TTestProtected = class(TTestCase)
  private
    FDir, FOut: string;
    FOldAsk: TPermitAsk;
    procedure Cmd(const ALine: string);
    // of own, foreign, ai, module and user: + allowed, ? asks, - denied
    function Who(const AName: string; AEffect: TCmdEffect = ceFileWrite): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure NamesFromText;
    procedure Program_;
    procedure Scripts;
    procedure Outside;
    procedure FoldersAbove;
    procedure OnlyWriting;
    procedure OtherNames;
    procedure Streams;
    procedure Junctions;
    procedure ShortNames;
    procedure OtherWay;
    procedure Devices;
    procedure WithoutUser;
    procedure CallerCounts;
    procedure YesDoesNotHelp;
    procedure ScriptIsAsked;
    procedure DllQuestion;
    procedure ChosenFile;
    procedure ChosenIsNoWayAround;
    procedure Gates;
    procedure RealFolders;
  end;

implementation

uses
  uConsoleExec, uUtils, uMcpGuard, THFileGate, THScriptFiles;

function GetVolumeNameForVolumeMountPointW(MountPoint, VolumeName: PWideChar; Len: DWORD): BOOL; stdcall;
  external 'kernel32.dll';

const
  SIGNS: array[TPermitAnswer] of Char = ('+', '?', '-');
  PROG = '?--++';
  SCR = '+--++';
  ELSEWHERE = '++?++';

var
  Asked: Integer;
  LastText: string;

function YesAsk(const Actor: TActor; const Text: string; const Calls: TCmdCalls; out Said: string): Boolean;
begin
  Inc(Asked);
  Result := True;
end;

function YesScript(const ATitle, AText: string; OfferAll: Boolean): TMcpAnswer;
begin
  Inc(Asked);
  LastText := ATitle + AText;
  Result := maAllow;
end;

procedure TTestProtected.Cmd(const ALine: string);
begin
  FOut := '';
  ExecConsoleApp(GetEnvironmentVariable('ComSpec'), '/c ' + ALine, nil, FOut);
end;

procedure TTestProtected.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_prot_' + IntToStr(GetProcessID) + '\';
  ForceDirectories(FDir + 'app\longer scripts\sub');
  ForceDirectories(FDir + 'app2');
  WriteFileAtomic(FDir + 'app\settings.json', '{}');
  ProtectFolder(FDir + 'app\', prProgram);
  ProtectFolder(FDir + 'app\longer scripts\', prScripts);
  FOldAsk := PermitAsk;
  Asked := 0;
end;

procedure TTestProtected.TearDown;
begin
  PopActors(0);
  PermitAsk := FOldAsk;
  ScriptAskUser := nil;
  UnprotectFolder(FDir + 'app\');
  UnprotectFolder(FDir + 'app\longer scripts\');
  // junctions first, without what they lead to
  RemoveDir(FDir + 'link');
  RemoveDir(FDir + 'app\longer scripts\away');
  Cmd('rd /s /q "' + ExcludeTrailingPathDelimiter(FDir) + '"');
end;

function TTestProtected.Who(const AName: string; AEffect: TCmdEffect): string;
const
  KINDS: array[0..4] of TActorKind = (akOwnScript, akForeignScript, akAi, akModule, akUser);
var
  K: TActorKind;
begin
  Result := '';
  for K in KINDS do
  begin
    PushActor(K);
    try
      Result := Result + SIGNS[PermitAnswer(CmdCall(AEffect, AName)[0])];
    finally
      PopActor;
    end;
  end;
end;

procedure TTestProtected.Program_;
begin
  AssertEquals('there', PROG, Who(FDir + 'app\settings.json'));
  AssertEquals('new', PROG, Who(FDir + 'app\new.dll'));
  AssertEquals('new folder', PROG, Who(FDir + 'app\a\b\new.dll'));
  AssertEquals('delete', PROG, Who(FDir + 'app\settings.json', ceFileDelete));
end;

procedure TTestProtected.Scripts;
begin
  AssertEquals('new', SCR, Who(FDir + 'app\longer scripts\a.ths'));
  AssertEquals('below', SCR, Who(FDir + 'app\longer scripts\sub\a.ths'));
  AssertEquals('delete', SCR, Who(FDir + 'app\longer scripts\a.ths', ceFileDelete));
  AssertEquals('the folder', PROG, Who(FDir + 'app\longer scripts'));
end;

procedure TTestProtected.Outside;
begin
  AssertEquals('longer name', ELSEWHERE, Who(FDir + 'app2\a.bin'));
  AssertEquals('beside', ELSEWHERE, Who(FDir + 'a.bin'));
  AssertEquals('no name', ELSEWHERE, Who(''));
end;

// renaming them takes the protected one away
procedure TTestProtected.FoldersAbove;
begin
  AssertEquals('itself', PROG, Who(FDir + 'app'));
  AssertEquals('with delimiter', PROG, Who(FDir + 'app\'));
  AssertEquals('above', PROG, Who(ExcludeTrailingPathDelimiter(FDir)));
end;

procedure TTestProtected.OnlyWriting;
begin
  AssertEquals(ELSEWHERE, Who(FDir + 'app\settings.json', ceFileRead));
end;

procedure TTestProtected.OtherNames;
var
  Vol: array[0..99] of WideChar;
  Old: string;
begin
  AssertEquals('case, slashes', PROG, Who(StringReplace(UpperCase(FDir) + 'APP\X', '\', '/',
    [rfReplaceAll])));
  AssertEquals('up', PROG, Who(FDir + 'app2\..\app\x'));
  AssertEquals('out', ELSEWHERE, Who(FDir + 'app\..\x'));
  AssertEquals('long', PROG, Who('\\?\' + FDir + 'app\x'));
  AssertTrue(GetVolumeNameForVolumeMountPointW(PWideChar(UTF8Decode(ExtractFileDrive(FDir) + '\')),
    Vol, Length(Vol)));
  AssertEquals('volume', PROG, Who(UTF8Encode(UnicodeString(PWideChar(@Vol))) +
    Copy(FDir, Length(ExtractFileDrive(FDir)) + 2, MaxInt) + 'app\x'));
  AssertEquals('dot', PROG, Who(FDir + 'app.\x'));
  AssertEquals('dot at the end', PROG, Who(FDir + 'app\settings.json.'));
  Old := GetCurrentDir;
  try
    SetCurrentDir(FDir + 'app');
    AssertEquals('relative', PROG, Who('settings.json'));
  finally
    SetCurrentDir(Old);
  end;
end;

procedure TTestProtected.Streams;
begin
  AssertEquals('of a file', PROG, Who(FDir + 'app\settings.json:x'));
  AssertEquals('the contents', PROG, Who(FDir + 'app\settings.json::$DATA'));
  AssertEquals('of the folder', PROG, Who(FDir + 'app:x'));
  AssertEquals('folder by type', PROG, Who(FDir + 'app::$INDEX_ALLOCATION\x'));
end;

procedure TTestProtected.Junctions;
begin
  Cmd('mklink /J "' + FDir + 'link" "' + FDir + 'app"');
  AssertTrue('made: ' + FOut, DirectoryExists(FDir + 'link'));
  AssertEquals('there', PROG, Who(FDir + 'link\settings.json'));
  AssertEquals('new', PROG, Who(FDir + 'link\new.dll'));
  AssertEquals('scripts', SCR, Who(FDir + 'link\longer scripts\a.ths'));
  // out of the scripts folder: what it leads to counts
  Cmd('mklink /J "' + FDir + 'app\longer scripts\away" "' + FDir + 'app2"');
  AssertEquals('away', ELSEWHERE, Who(FDir + 'app\longer scripts\away\a.bin'));
  AssertEquals('the link', SCR, Who(FDir + 'app\longer scripts\away', ceFileDelete));
  // a link to nothing would make the file there
  RemoveDir(FDir + 'link');
  Cmd('mklink /J "' + FDir + 'link" "' + FDir + 'none"');
  AssertEquals('to nothing', '?--++', Who(FDir + 'link\a.bin'));
end;

procedure TTestProtected.ShortNames;
var
  Short: string;
begin
  Short := ExtractShortPathName(FDir + 'app\longer scripts\');
  if Pos('~', ExtractFileName(ExcludeTrailingPathDelimiter(Short))) = 0 then
    Exit; // switched off for this drive
  AssertEquals(SCR, Who(Short + 'a.ths'));
end;

procedure TTestProtected.OtherWay;
var
  Share: string;
begin
  Share := '\\localhost\' + FDir[1] + '$' + Copy(FDir, 3, MaxInt);
  if DirectoryExists(Share) then
    AssertEquals('share', '?--++', Who(Share + 'app\x'));
  AssertEquals('device path', '?--++', Who('\\.\' + FDir + 'app\x'));
end;

procedure TTestProtected.Devices;
begin
  AssertEquals('port', Ord(prNone), Ord(ProtectionOf('\\.\COM1')));
  AssertEquals('pipe', Ord(prNone), Ord(ProtectionOf('\\.\pipe\x')));
  AssertEquals('drive', Ord(prNone), Ord(ProtectionOf('\\.\PhysicalDrive0')));
end;

procedure TTestProtected.WithoutUser;
begin
  PushActor(akOwnScript, [rfNoUser]);
  AssertTrue('program', PermitAnswer(CmdCall(ceFileWrite, FDir + 'app\x')[0]) = paDeny);
  AssertTrue('scripts', PermitAnswer(CmdCall(ceFileWrite,
    FDir + 'app\longer scripts\x')[0]) = paAllow);
end;

procedure TTestProtected.CallerCounts;
begin
  PushActor(akAi);
  PushActor(akOwnScript);
  AssertTrue('own script of the ai', PermitAnswer(CmdCall(ceFileWrite,
    FDir + 'app\longer scripts\x')[0]) = paDeny);
  PushActor(akModule);
  AssertTrue('module', PermitAnswer(CmdCall(ceFileWrite, FDir + 'app\x')[0]) = paDeny);
end;

procedure TTestProtected.YesDoesNotHelp;
begin
  PermitAsk := @YesAsk;
  PushActor(akAi);
  AssertFalse('write', Permit(ceFileWrite, FDir + 'app\x'));
  AssertFalse('delete', Permit(ceFileDelete, FDir + 'app\settings.json'));
  AssertEquals('not asked', 0, Asked);
  try
    PermitCheck(ceFileWrite, FDir + 'app\x');
    Fail('allowed');
  except
    on E: EPermitDenied do
      AssertTrue(E.Message, Pos('Not allowed in the folders of Tiny Hexer: ', E.Message) = 1);
  end;
end;

// not with the text for ai tools, and not counted as one of their questions
procedure TTestProtected.ScriptIsAsked;
begin
  PermitAsk := @McpPermitAsk;
  PushActor(akOwnScript, [], 'x.ths');
  AssertFalse('nobody to ask', Permit(ceFileWrite, FDir + 'app\settings.json'));
  ScriptAskUser := @YesScript;
  AssertTrue('asked', Permit(ceFileWrite, FDir + 'app\settings.json'));
  AssertEquals(1, Asked);
  AssertTrue(LastText, (Pos('"x.ths"', LastText) > 0) and
    (Pos('app\settings.json', LastText) > 0) and (Pos('AI', LastText) = 0));
end;

// it says what a yes means
procedure TTestProtected.DllQuestion;
begin
  PermitAsk := @McpPermitAsk;
  ScriptAskUser := @YesScript;
  PushActor(akOwnScript, [], 'x.ths');
  AssertTrue(Permit(ceLoadDll, 'user32.dll, function A'));
  AssertTrue(LastText, (Pos('"x.ths"', LastText) > 0) and
    (Pos('everything that Tiny Hexer can do', LastText) > 0) and
    (Pos('user32.dll, function A', LastText) > 0) and
    (Pos('until the script ends', LastText) > 0) and
    (Pos('files of Tiny Hexer itself', LastText) = 0));
end;

// the user chose the file in the dialog to save: no second question
procedure TTestProtected.ChosenFile;
var
  F, Other: string;
begin
  PermitAsk := @YesAsk;
  F := FDir + 'app\settings.json';
  Other := FDir + 'app\other.json';
  PushActor(akOwnScript);
  PermitChosen(F);
  AssertTrue(Permit(ceFileWrite, F));
  AssertTrue('again, another spelling', Permit(ceFileWrite, FDir + 'APP\.\Settings.json'));
  AssertEquals('not asked', 0, Asked);
  AssertTrue(Permit(ceFileWrite, Other));
  AssertEquals('another file asks', 1, Asked);
  AssertTrue(Permit(ceFileDelete, F));
  AssertEquals('deleting asks', 2, Asked);
  // a script that this one runs, and what a module does because of an event
  PushActor(akOwnScript);
  AssertTrue(Permit(ceFileWrite, F));
  AssertEquals('another script asks', 3, Asked);
  PopActor;
  PushActor(akModule, [rfEvent]);
  AssertTrue(Permit(ceFileWrite, F));
  AssertEquals('an event asks', 4, Asked);
  PopActor;
  PopActor;
  PushActor(akOwnScript);
  AssertTrue(Permit(ceFileWrite, F));
  AssertEquals('the next run asks', 5, Asked);
end;

procedure TTestProtected.ChosenIsNoWayAround;
var
  F: string;
  K: TActorKind;
begin
  PermitAsk := @YesAsk;
  F := FDir + 'app\settings.json';
  for K in [akForeignScript, akAi] do
  begin
    PushActor(K);
    PermitChosen(F);
    AssertFalse(ACTOR_NAMES[K], Permit(ceFileWrite, F));
    PopActor;
  end;
  PushActor(akAi);
  PushActor(akOwnScript);
  PermitChosen(F);
  AssertFalse('own script of the ai', Permit(ceFileWrite, F));
  PermitChosen(FDir + 'free.txt');
  Asked := 0;
  AssertTrue(Permit(ceFileWrite, FDir + 'free.txt'));
  AssertEquals('the ai still asks', 1, Asked);
  PopActors(0);
  // the name leads elsewhere after the dialog
  PushActor(akOwnScript);
  Cmd('mklink /J "' + FDir + 'link" "' + FDir + 'app2"');
  AssertTrue('junction', DirectoryExists(FDir + 'link'));
  PermitChosen(FDir + 'link\settings.json');
  RemoveDir(FDir + 'link');
  Cmd('mklink /J "' + FDir + 'link" "' + FDir + 'app"');
  Asked := 0;
  AssertTrue(Permit(ceFileWrite, FDir + 'link\settings.json'));
  AssertEquals('asks again', 1, Asked);
  PushActor(akOwnScript, [rfNoUser]);
  AssertFalse('nobody there', Permit(ceFileWrite, F));
end;

// every way to change a file
procedure TTestProtected.Gates;
var
  i: Integer;
  F: string;
  Was: Boolean;
begin
  PermitAsk := @YesAsk;
  F := FDir + 'app\settings.json';
  WriteFileAtomic(FDir + 'a.bin', 'a');
  PushActor(akForeignScript);
  for i := 0 to 7 do
  begin
    Was := False;
    try
      case i of
        0: TGateFileStream.Create(F, fmOpenReadWrite).Free;
        1: TGateFileStream.CreateEmpty(FDir + 'app\n', fmOpenReadWrite).Free;
        2: TGateSave.Create(F).Free;
        3: GateDelete(F);
        4: GateRename(F, FDir + 'b.bin');
        5: GateRename(FDir + 'a.bin', F + '2');
        6: GateResize(F, 0);
        7: GateRename(ExcludeTrailingPathDelimiter(FDir) + '\app', FDir + 'gone');
      end;
    except
      on EPermitDenied do
        Was := True;
    end;
    AssertTrue('way ' + IntToStr(i), Was);
  end;
  AssertEquals('unchanged', 2, OwnSize(F));
  AssertEquals('not asked', 0, Asked);
  // a name without path is in the folder of windows, not in the current one
  AssertTrue('free', PermitAnswer(CmdCall(ceFileWrite, FDir + 'a.bin')[0]) = paAllow);
end;

// they register themselves
procedure TTestProtected.RealFolders;
begin
  AssertEquals('program', Ord(prProgram), Ord(ProtectionOf(ParamStr(0))));
  AssertEquals('scripts', Ord(prScripts), Ord(ProtectionOf(ScriptsFolder + 'x.ths')));
  AssertTrue('settings known', SettingsDir <> '');
  AssertEquals('settings', Ord(prProgram), Ord(ProtectionOf(SettingsDir + 'settings.json')));
  AssertEquals('bridge', Ord(prProgram), Ord(ProtectionOf(SettingsDir + 'mcp.json')));
end;

procedure TTestProtected.NamesFromText;

  procedure Name(const AText, AWanted: string);
  begin
    AssertEquals(AText, AWanted, FileNameFromText(AText));
  end;

begin
  Name('\\.\PHYSICALDRIVE0 sectors 0-65535', 'PHYSICALDRIVE0 sectors 0-65535');
  Name('\\.\C: (\\.\PHYSICALDRIVE0, partition 1) sector 7', 'C (PHYSICALDRIVE0, partition 1) sector 7');
  Name('a\b/c:d*e?f"g<h>i|j', 'a b c d e f g h i j');
  Name('>a'#9#13#10'b'#127, 'a b');
  Name('name. . ', 'name');
  Name('..name', '..name');
  Name('Ä€ 1.x', 'Ä€ 1.x');
  Name('con', '_con');
  Name('NUL.txt', '_NUL.txt');
  Name('aux .b', '_aux .b');
  Name('COM1', '_COM1');
  Name('LPT³.a', '_LPT³.a');
  Name('COM', 'COM');
  Name('COM10', 'COM10');
  Name('console', 'console');
  Name('***', '');
end;

initialization
  RegisterTest(TTestProtected);

end.
