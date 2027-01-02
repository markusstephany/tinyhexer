(*
  Tiny Hexer - mcp: what the program and the bridge share
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the status files of the running instances and the json-rpc errors, used by
  uMcpServer, the main window and thmcp. thmcp has no LCL: SysUtils, Classes,
  Windows, fpjson and LazUtils only
*)
unit uMcpShared;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser;

const
  // each instance has its own: with its process id
  MCP_STATUS_MASK = 'mcp*.json';
  // the folder below %APPDATA% with the settings and the status files
  TH_SETTINGS_FOLDER = 'Tiny Hexer';
  // the header with the id of a connection
  MCP_SESSION_HEADER = 'Mcp-Session-Id';

type
  // a running Tiny Hexer with a server
  TMcpInstance = record
    Port: Integer;
    Token: string;
    Pid: Cardinal;
    Number: Integer;
    Name: string;
  end;

  TMcpMessageEvent = procedure(const Json: string);

  { takes what the server answers while it arrives. json is the answer itself; of an event
    stream the messages before the answer go to OnMessage at once }
  TMcpAnswerStream = class(TStream)
  private
    FText: string;
    FAnswer: string;
    // events have come
    FStream: Boolean;
    FOnMessage: TMcpMessageEvent;
    function IsEvents: Boolean;
    procedure TakeEvents;
    function GetAnswer: string;
  public
    constructor Create(AOnMessage: TMcpMessageEvent);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
    // an event stream that ended without the answer
    function BrokeOff: Boolean;
    property Answer: string read GetAnswer;
  end;

// without a path
function McpStatusFile(Pid: Cardinal): string;
// the text of a status file
function McpStatusJson(const Instance: TMcpInstance): string;
{ reads the text of a status file; True if it has a port and a key. never raises; Pid is
  set whenever the text is a json object }
function McpParseStatus(const Json: string; out Instance: TMcpInstance): Boolean;
// the process that listens on this port of 127.0.0.1 (or of all addresses); 0: none
function McpPortOwner(Port: Integer): Cardinal;
// the process is a tinyhexer.exe
function McpIsTinyHexer(Pid: Cardinal): Boolean;
{ the message "initialize" of a client; Client: the name it gives itself, may be '' }
function McpIsInitialize(const Body: string; out Client: string): Boolean;
// a json-rpc error message; Id nil: without one, mcp allows no null
function McpRpcError(Id: TJSONData; Code: Integer; const Msg: string): string;
{ the error answer to the request in Body; '' for a notification and for what is
  no request }
function McpErrorForRequest(const Body, Msg: string): string;
{ for a client on stdio: the error of an answer with a http status other than 200. the
  json-rpc error in Answer with the id of the request, without one if the request has none
  that can be read; '' for a notification }
function McpErrorFromHttp(const Body, Answer: string; Status: Integer): string;

{ a list as the answer of a tool: the text of an object with it, {"<Name>": [...]}.
  some clients read json in a text themselves and take no array there. frees List }
function McpListText(const Name: string; List: TJSONArray): string;

implementation

uses
  Windows;

const
  TCP_TABLE_OWNER_PID_LISTENER = 3;
  AF_INET = 2;
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;

type
  TMibTcpRowOwnerPid = record
    dwState, dwLocalAddr, dwLocalPort, dwRemoteAddr, dwRemotePort, dwOwningPid: DWORD;
  end;

function GetExtendedTcpTable(pTcpTable: Pointer; var pdwSize: DWORD; bOrder: BOOL;
  ulAf: ULONG; TableClass: Integer; Reserved: ULONG): DWORD; stdcall;
  external 'iphlpapi.dll';
function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD;
  lpExeName: PWideChar; var lpdwSize: DWORD): BOOL; stdcall;
  external kernel32 name 'QueryFullProcessImageNameW';

function McpPortOwner(Port: Integer): Cardinal;
var
  Size: DWORD;
  Buf: array of Byte;
  i: Integer;
  Row: ^TMibTcpRowOwnerPid;
begin
  Result := 0;
  Size := 0;
  Buf := nil;
  GetExtendedTcpTable(nil, Size, False, AF_INET, TCP_TABLE_OWNER_PID_LISTENER, 0);
  if Size = 0 then
    Exit;
  SetLength(Buf, Size + 1024);
  Size := Length(Buf);
  if GetExtendedTcpTable(@Buf[0], Size, False, AF_INET, TCP_TABLE_OWNER_PID_LISTENER, 0) <> 0 then
    Exit;
  for i := 0 to Integer(PDWORD(@Buf[0])^) - 1 do
  begin
    Row := @Buf[SizeOf(DWORD) + i * SizeOf(TMibTcpRowOwnerPid)];
    // the port in network byte order in the low word; 127.0.0.1 before all addresses
    if Swap(Word(Row^.dwLocalPort)) = Port then
      if Row^.dwLocalAddr = $0100007F then
        Exit(Row^.dwOwningPid)
      else if Row^.dwLocalAddr = 0 then
        Result := Row^.dwOwningPid;
  end;
end;

function McpIsTinyHexer(Pid: Cardinal): Boolean;
var
  h: THandle;
  Name: array[0..MAX_PATH] of WideChar;
  Len: DWORD;
begin
  Result := False;
  if Pid = 0 then
    Exit;
  h := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, Pid);
  if h = 0 then
    Exit;
  try
    Len := Length(Name);
    if QueryFullProcessImageNameW(h, 0, @Name[0], Len) then
      Result := SameText(ExtractFileName(UTF8Encode(UnicodeString(PWideChar(@Name[0])))),
        'tinyhexer.exe');
  finally
    CloseHandle(h);
  end;
end;

function McpStatusFile(Pid: Cardinal): string;
begin
  Result := Format('mcp-%u.json', [Pid]);
end;

function McpStatusJson(const Instance: TMcpInstance): string;
var
  O: TJSONObject;
  SL: TStringList;
begin
  O := TJSONObject.Create;
  SL := TStringList.Create;
  try
    O.Add('port', Instance.Port);
    O.Add('token', Instance.Token);
    O.Add('pid', Int64(Instance.Pid));
    O.Add('number', Instance.Number);
    O.Add('name', Instance.Name);
    SL.Text := O.FormatJSON; // lines as in a text file
    Result := SL.Text;
  finally
    SL.Free;
    O.Free;
  end;
end;

function McpParseStatus(const Json: string; out Instance: TMcpInstance): Boolean;
var
  D: TJSONData;
  S: string;
begin
  Result := False;
  Instance := Default(TMcpInstance);
  S := Json;
  if Copy(S, 1, 3) = #$EF#$BB#$BF then
    Delete(S, 1, 3);
  try
    D := GetJSON(S);
    try
      if D is TJSONObject then
      begin
        Instance.Pid := Cardinal(TJSONObject(D).Get('pid', Int64(0)));
        Instance.Port := TJSONObject(D).Get('port', 0);
        Instance.Token := TJSONObject(D).Get('token', '');
        Instance.Number := TJSONObject(D).Get('number', 0);
        Instance.Name := TJSONObject(D).Get('name', '');
        Result := (Instance.Port > 0) and (Instance.Token <> '');
      end;
    finally
      D.Free;
    end;
  except
    Result := False; // damaged, or being written just now
  end;
end;

function McpRpcError(Id: TJSONData; Code: Integer; const Msg: string): string;
var
  O, E: TJSONObject;
begin
  O := TJSONObject.Create;
  try
    O.Add('jsonrpc', '2.0');
    if Assigned(Id) then
      O.Add('id', Id.Clone);
    E := TJSONObject.Create;
    E.Add('code', Code);
    E.Add('message', Msg);
    O.Add('error', E);
    Result := O.AsJSON;
  finally
    O.Free;
  end;
end;

function McpErrorForRequest(const Body, Msg: string): string;
var
  D: TJSONData;
  Id: TJSONData;
begin
  Result := '';
  try
    D := GetJSON(Body);
  except
    Exit;
  end;
  try
    if not (D is TJSONObject) then
      Exit;
    Id := TJSONObject(D).Find('id');
    if Id = nil then
      Exit; // a notification gets no answer
    Result := McpRpcError(Id, -32000, Msg);
  finally
    D.Free;
  end;
end;

function ParseObject(const S: string): TJSONObject;
var
  D: TJSONData;
begin
  Result := nil;
  try
    D := GetJSON(S);
  except
    Exit;
  end;
  if D is TJSONObject then
    Result := TJSONObject(D)
  else
    D.Free;
end;

function McpIsInitialize(const Body: string; out Client: string): Boolean;
var
  O: TJSONObject;
  D: TJSONData;
begin
  Client := '';
  O := ParseObject(Body);
  try
    Result := (O <> nil) and (O.Find('method') is TJSONString) and
      (O.Strings['method'] = 'initialize') and (O.Find('id') <> nil);
    if not Result then
      Exit;
    D := O.FindPath('params.clientInfo.name');
    if D is TJSONString then
      Client := D.AsString;
  finally
    O.Free;
  end;
end;

{ TMcpAnswerStream }

constructor TMcpAnswerStream.Create(AOnMessage: TMcpMessageEvent);
begin
  inherited Create;
  FOnMessage := AOnMessage;
end;

function TMcpAnswerStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result := 0;
end;

function TMcpAnswerStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := 0;
end;

function TMcpAnswerStream.Write(const Buffer; Count: Longint): Longint;
var
  L: Integer;
begin
  Result := Count;
  if Count <= 0 then
    Exit;
  L := Length(FText);
  SetLength(FText, L + Count);
  Move(Buffer, FText[L + 1], Count);
  if IsEvents then
    TakeEvents;
end;

// the server sends them as "event: message", json begins with a brace
function TMcpAnswerStream.IsEvents: Boolean;
begin
  Result := FStream or (Copy(FText, 1, 6) = 'event:') or (Copy(FText, 1, 5) = 'data:');
end;

procedure TMcpAnswerStream.TakeEvents;
var
  p: Integer;
  Lines: TStringList;
  O: TJSONObject;
  Data: string;
  i: Integer;
begin
  // lines may end with cr lf; inside json a cr is escaped
  FText := StringReplace(FText, #13, '', [rfReplaceAll]);
  Lines := TStringList.Create;
  try
    repeat
      // an event ends with an empty line
      p := Pos(#10#10, FText);
      if p = 0 then
        Break;
      Lines.Text := Copy(FText, 1, p);
      Delete(FText, 1, p + 1);
      Data := '';
      for i := 0 to Lines.Count - 1 do
        if Copy(Lines[i], 1, 5) = 'data:' then
          Data := Data + Trim(Copy(Lines[i], 6, MaxInt));
      O := ParseObject(Data);
      try
        if (O <> nil) and (O.Find('method') <> nil) then
        begin
          if Assigned(FOnMessage) then
            FOnMessage(Data);
        end
        else if Data <> '' then
          FAnswer := Data;
      finally
        O.Free;
      end;
      FStream := True;
    until False;
  finally
    Lines.Free;
  end;
end;

function TMcpAnswerStream.GetAnswer: string;
begin
  if IsEvents then
    Result := FAnswer
  else
    Result := FText;
end;

function TMcpAnswerStream.BrokeOff: Boolean;
begin
  Result := IsEvents and (FAnswer = '');
end;

function McpErrorFromHttp(const Body, Answer: string; Status: Integer): string;
var
  Req, Ans, Err: TJSONObject;
  Id: TJSONData;
begin
  Req := ParseObject(Body);
  Ans := ParseObject(Answer);
  try
    Id := nil;
    if Req <> nil then
    begin
      Id := Req.Find('id');
      if Id = nil then
        Exit(''); // a notification gets no answer
      if not (Id.JSONType in [jtString, jtNumber]) then
        Id := nil;
    end;
    Err := nil;
    if (Ans <> nil) and (Ans.Find('error') is TJSONObject) then
      Err := Ans.Objects['error'];
    if (Err <> nil) and (Err.Find('code') is TJSONNumber) and (Err.Find('message') is TJSONString) then
    begin
      Ans.Delete('id');
      if Id <> nil then
        Ans.Add('id', Id.Clone);
      Result := Ans.AsJSON;
    end
    else
      Result := McpRpcError(Id, -32000, Format('Tiny Hexer answered HTTP %d: %s', [Status, Answer]));
  finally
    Ans.Free;
    Req.Free;
  end;
end;

function McpListText(const Name: string; List: TJSONArray): string;
var
  O: TJSONObject;
begin
  O := TJSONObject.Create([Name, List]);
  try
    Result := O.FormatJSON;
  finally
    O.Free;
  end;
end;

end.
