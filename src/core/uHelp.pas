(*
  Tiny Hexer - help
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the help consists of html pages in the folder "help" next to the program
  (or, when running from the source tree, in <tree>\help for bin\tinyhexer.exe or bin\dbg\tinyhexer.exe).
  which page belongs to a topic is in help\data\topics.txt. a topic is the class
  name of a window, another name ("version") or the help context number of a
  message. a topic without a page shows the index page. the pages are opened in
  the default browser.
*)

unit uHelp;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Forms;

resourcestring
  SHelpFileMissing = 'Help folder not found: %s';

{ folder of the help pages with trailing backslash ('' if there is none) }
function HelpFolder: string;
{ file of the page that topics.txt names, '' if there is none }
function HelpTopicPage(const ATopic: string): string;
{ the same, but the index page if there is none }
function HelpTopicPath(const AKeyword: string): string;
function HelpContextPath(AContext: Integer): string;
procedure ShowHelpKeyword(const AKeyword: string);
procedure ShowHelpContext(AContext: Integer);
var
  { for tests: the path is stored here instead of opening the help }
  HelpHook: procedure(const ATopic: string) of object = nil;
  { for tests: folder of the help pages instead of the search next to the program }
  HelpFolderOverride: string = '';

implementation

uses
  Classes, Windows, uVclDialogs, uUtils;

const
  HELP_DIR = 'help';
  HELP_INDEX = 'index.html';
  HELP_TOPICS = 'data' + PathDelim + 'topics.txt';
  TOPIC_SEP = ' | ';

function HelpFolder: string;
var
  ExeDir: string;
begin
  if HelpFolderOverride <> '' then
  begin
    Result := IncludeTrailingPathDelimiter(HelpFolderOverride);
    Exit;
  end;
  ExeDir := ExtractFilePath(ParamStr(0));
  Result := ExeDir + HELP_DIR + PathDelim;
  if FileExists(Result + HELP_INDEX) then
    Exit;
  // source tree: bin\tinyhexer.exe (or bin\dbg\tinyhexer.exe) and help\
  Result := ExpandFileName(ExeDir + '..' + PathDelim + HELP_DIR) + PathDelim;
  if FileExists(Result + HELP_INDEX) then
    Exit;
  Result := ExpandFileName(ExeDir + '..' + PathDelim + '..' + PathDelim + HELP_DIR) + PathDelim;
  if not FileExists(Result + HELP_INDEX) then
    Result := '';
end;

function HelpTopicPage(const ATopic: string): string;
var
  F, S: string;
  L: TStringList;
  n: Integer;
begin
  Result := '';
  F := HelpFolder;
  if (F = '') or (ATopic = '') or not FileExists(F + HELP_TOPICS) then
    Exit;
  L := TStringList.Create;
  try
    L.LoadFromFile(F + HELP_TOPICS);
    for S in L do
    begin
      n := Pos(TOPIC_SEP, S);
      if (n > 1) and (S[1] <> '#') and SameText(Copy(S, 1, n - 1), ATopic) then
      begin
        Result := F + SetDirSeparators(Trim(Copy(S, n + Length(TOPIC_SEP), MaxInt)));
        Break;
      end;
    end;
  finally
    L.Free;
  end;
  if not FileExists(Result) then
    Result := '';
end;

function HelpTopicPath(const AKeyword: string): string;
begin
  Result := HelpTopicPage(AKeyword);
  if (Result = '') and (HelpFolder <> '') then
    Result := HelpFolder + HELP_INDEX;
end;

function HelpContextPath(AContext: Integer): string;
begin
  Result := HelpTopicPath(IntToStr(AContext));
end;

procedure OpenPage(const APath: string);
begin
  if Assigned(HelpHook) then
  begin
    HelpHook(APath);
    Exit;
  end;
  if APath = '' then
    raise Exception.CreateFmt(SHelpFileMissing,
      [ExtractFilePath(ParamStr(0)) + HELP_DIR]);
  ShellOpen(APath);
end;

procedure ShowHelpKeyword(const AKeyword: string);
begin
  OpenPage(HelpTopicPath(AKeyword));
end;

procedure ShowHelpContext(AContext: Integer);
begin
  OpenPage(HelpContextPath(AContext));
end;

initialization
  uVclDialogs.DialogHelp := @ShowHelpContext;

end.
