(*
  Tiny Hexer - the connections of ai tools
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  each "initialize" of a client gets an id (header Mcp-Session-Id), which it
  sends with every request. here is who it is and the folders that the user has
  allowed it until it disconnects. only in memory, main thread only.
*)
unit uMcpConnection;

{$mode objfpc}{$H+}

interface

uses
  uCmdEffect;

const
  // more are not remembered: the one that was not used for the longest time goes
  MCP_MAX_CONNECTIONS = 64;

// a new connection. AId: a new random key; AClient: the name the client gives itself
procedure McpConnect(const AId, AClient: string);
{ the id that a request has sent, '' if it cannot be one. an unknown one gets a new
  connection without a name: Tiny Hexer was started again and the client did not notice }
function McpConnection(const AId: string): string;
procedure McpDisconnect(const AId: string);
// the server stops: nothing is allowed any more
procedure McpForgetFolders;
// for a question: one short line, 'An AI tool' if it has no name
function McpClientName(const AId: string): string;

// AFolder: PermitFolder (uPermit)
procedure McpAllowFolder(const AId: string; AEffect: TCmdEffect; const AFolder: string);
function McpFolderAllowed(const AId: string; AEffect: TCmdEffect; const AFolder: string): Boolean;

var
  // the connection whose request is answered now, '' for none
  McpRequestOf: string = '';

implementation

uses
  SysUtils, uMcpText;

const
  // of McpNewToken
  ID_LENGTH = 48;
  MAX_NAME = 60;

type
  TAllowed = record
    Effect: TCmdEffect;
    Folder: string;
  end;

  TConnection = record
    Id, Client: string;
    Allowed: array of TAllowed;
  end;

var
  // the last one was used last
  List: array of TConnection;

function IndexOf(const AId: string): Integer;
begin
  Result := High(List);
  while (Result >= 0) and ((AId = '') or (List[Result].Id <> AId)) do
    Dec(Result);
end;

function IsId(const S: string): Boolean;
var
  c: Char;
begin
  for c in S do
    if not (c in ['0'..'9', 'a'..'f']) then
      Exit(False);
  Result := Length(S) = ID_LENGTH;
end;

procedure McpConnect(const AId, AClient: string);
var
  C: TConnection;
begin
  McpDisconnect(AId);
  if Length(List) >= MCP_MAX_CONNECTIONS then
    Delete(List, 0, 1);
  C := Default(TConnection);
  C.Id := AId;
  C.Client := AClient;
  Insert(C, List, Length(List));
end;

function McpConnection(const AId: string): string;
var
  i: Integer;
  C: TConnection;
begin
  if not IsId(AId) then
    Exit('');
  Result := AId;
  i := IndexOf(AId);
  if i < 0 then
    McpConnect(AId, '')
  else if i < High(List) then
  begin
    C := List[i];
    Delete(List, i, 1);
    Insert(C, List, Length(List));
  end;
end;

procedure McpDisconnect(const AId: string);
var
  i: Integer;
begin
  i := IndexOf(AId);
  if i >= 0 then
    Delete(List, i, 1);
end;

procedure McpForgetFolders;
var
  i: Integer;
begin
  for i := 0 to High(List) do
    List[i].Allowed := nil;
end;

function McpClientName(const AId: string): string;
var
  i, n: Integer;
begin
  Result := '';
  i := IndexOf(AId);
  if i >= 0 then
    Result := Trim(McpGuardText(List[i].Client));
  if Length(Result) > MAX_NAME then
  begin
    // not inside of a utf-8 character
    n := MAX_NAME;
    while (n > 0) and (Ord(Result[n + 1]) and $C0 = $80) do
      Dec(n);
    Result := Copy(Result, 1, n) + '...';
  end;
  if Result = '' then
    Result := 'An AI tool';
end;

procedure McpAllowFolder(const AId: string; AEffect: TCmdEffect; const AFolder: string);
var
  A: TAllowed;
  i: Integer;
begin
  i := IndexOf(AId);
  if (i < 0) or (AFolder = '') or McpFolderAllowed(AId, AEffect, AFolder) then
    Exit;
  A.Effect := AEffect;
  A.Folder := AFolder;
  Insert(A, List[i].Allowed, Length(List[i].Allowed));
end;

function McpFolderAllowed(const AId: string; AEffect: TCmdEffect; const AFolder: string): Boolean;
var
  A: TAllowed;
  i: Integer;
begin
  Result := False;
  i := IndexOf(AId);
  if (i < 0) or (AFolder = '') then
    Exit;
  for A in List[i].Allowed do
    if (A.Effect = AEffect) and SameText(A.Folder, AFolder) then
      Exit(True);
end;

end.
