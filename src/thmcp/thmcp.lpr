(*
  Tiny Hexer - mcp bridge
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  thmcp - stdio bridge to the mcp server of Tiny Hexer

  AI tools that start their mcp servers as programs (Claude Desktop and others)
  run thmcp.exe; it reads JSON-RPC messages line by line from stdin, posts them
  to the HTTP server inside the running Tiny Hexer and writes the answers to
  stdout. Port and access key come from the file mcp-<process id>.json that each
  running Tiny Hexer writes next to its settings while its server runs. If no
  server answers, thmcp waits for one; with --start it starts tinyhexer.exe
  from its own folder. If several are running, the ai chooses one: list_instances and
  use_instance are answered here (uMcpBridge).

  Parameters:
    --settings <folder>  folder of settings.json
                         (default: %APPDATA%\Tiny Hexer)
    --start              start Tiny Hexer if none runs

  Messages for the user go to stderr; stdout carries only JSON-RPC.
*)
program thmcp;

{$mode objfpc}{$H+}

uses
  // first: strings are utf-8 as in Tiny Hexer (folders and texts of any language)
  LazUTF8,
  Windows, Classes, SysUtils, fphttpclient, ssockets, process, uMcpShared, uMcpBridge;

const
  START_WAIT_MS = 30000;
  // for the files of an instance in list_instances
  LIST_WAIT_MS = 3000;

var
  SettingsDir: string = '';
  StartIt: Boolean = False;
  Chosen: Cardinal = 0; // process id
  StdOut: THandleStream;
  Started: Boolean = False;
  // the "initialize" of the client: each Tiny Hexer that it talks to gets it once
  Hello: string = '';
  Sessions: array of record
    Target: TMcpInstance;
    Id: string; // of the connection, '' if it gave none
  end = nil;

procedure Log(const S: string);
var
  B: string;
  W: DWORD;
begin
  B := 'thmcp: ' + S + #13#10;
  WriteFile(GetStdHandle(STD_ERROR_HANDLE), B[1], Length(B), W, nil);
end;

procedure WriteMessage(const Json: string);
var
  S: string;
begin
  // one message per line: line breaks outside strings are only white space. none at
  // the end: the http answer ends with cr lf, and some clients refuse spaces after the json
  S := Trim(StringReplace(StringReplace(Json, #13, ' ', [rfReplaceAll]), #10, ' ',
    [rfReplaceAll])) + #10;
  StdOut.WriteBuffer(S[1], Length(S));
end;

{ the running ones, the smallest number first. the key goes only to a Tiny Hexer:
  the port listens in the process that the file names, and that is a
  tinyhexer.exe. so a program that took the port after Tiny Hexer ended gets no key }
function Running: TMcpInstances;
var
  R: TSearchRec;
  F: TFileStream;
  Json: string;
  T: TMcpInstance;
begin
  Result := nil;
  if FindFirst(SettingsDir + MCP_STATUS_MASK, faAnyFile, R) = 0 then
  try
    repeat
      Json := '';
      try
        F := TFileStream.Create(SettingsDir + R.Name, fmOpenRead or fmShareDenyWrite);
        try
          SetLength(Json, F.Size);
          if Json <> '' then
            F.ReadBuffer(Json[1], Length(Json));
        finally
          F.Free;
        end;
      except
        Continue; // being written just now
      end;
      if McpParseStatus(Json, T) and (T.Pid <> 0) and (McpPortOwner(T.Port) = T.Pid) and
        McpIsTinyHexer(T.Pid) then
        Insert(T, Result, Length(Result));
    until FindNext(R) <> 0;
  finally
    SysUtils.FindClose(R);
  end;
  McpSortByNumber(Result);
end;

type
  // prNoServer: nothing was sent (no connection), a retry is safe;
  // prLost: the connection broke after sending: the call may have run, no retry
  TPostResult = (prAnswer, prNoServer, prLost);

// the index in Sessions, -1: not connected yet. with another key it is a new server
function SessionOf(const Target: TMcpInstance): Integer;
begin
  Result := High(Sessions);
  while (Result >= 0) and ((Sessions[Result].Target.Pid <> Target.Pid) or
    (Sessions[Result].Target.Token <> Target.Token)) do
    Dec(Result);
end;

procedure KeepSession(const Target: TMcpInstance; const Id: string);
var
  i: Integer;
begin
  i := SessionOf(Target);
  if i < 0 then
  begin
    i := Length(Sessions);
    SetLength(Sessions, i + 1);
  end;
  Sessions[i].Target := Target;
  Sessions[i].Id := Id;
end;

// posts one message. AMethod DELETE: the end of the connection
function Post(const Target: TMcpInstance; const Body: string; out Status: Integer;
  out Answer: string; WaitMs: Integer = 0; const AMethod: string = 'POST'): TPostResult;
var
  C: TFPHTTPClient;
  Req: TStringStream;
  Res: TMcpAnswerStream;
  Client: string;
  Begins: Boolean;
  i: Integer;
begin
  Result := prNoServer;
  Begins := McpIsInitialize(Body, Client);
  Status := 0;
  Answer := '';
  C := TFPHTTPClient.Create(nil);
  Req := TStringStream.Create(Body);
  // a client gets what comes before the answer at once: a dialog waits
  Res := TMcpAnswerStream.Create(@WriteMessage);
  try
    C.KeepConnection := False;
    C.ConnectTimeout := 3000;
    if WaitMs > 0 then
      C.IOTimeout := WaitMs;
    C.AddHeader('Content-Type', 'application/json');
    C.AddHeader('Accept', 'application/json, text/event-stream');
    C.AddHeader('Authorization', 'Bearer ' + Target.Token);
    i := SessionOf(Target);
    if not Begins and (i >= 0) and (Sessions[i].Id <> '') then
      C.AddHeader(MCP_SESSION_HEADER, Sessions[i].Id);
    C.RequestBody := Req;
    try
      C.HTTPMethod(AMethod, Format('http://127.0.0.1:%d/mcp', [Target.Port]), Res, []);
      Status := C.ResponseStatusCode;
      Answer := Res.Answer;
      if Begins and (Status = 200) then
        KeepSession(Target, Trim(C.GetHeader(C.ResponseHeaders, MCP_SESSION_HEADER)));
      if Res.BrokeOff then
        Result := prLost
      else
        Result := prAnswer;
    except
      on E: ESocketError do
        if E.Code in [seHostNotFound, seCreationFailed, seConnectFailed, seConnectTimeOut] then
          Result := prNoServer
        else
          Result := prLost;
      on E: Exception do
        Result := prLost;
    end;
  finally
    Res.Free;
    Req.Free;
    C.Free;
  end;
end;

// the client has ended or begins again: what the user allowed it is over
procedure Disconnect;
const
  END_WAIT_MS = 1000;
var
  T: TMcpInstance;
  Answer: string;
  Status, i: Integer;
begin
  for T in Running do
  begin
    i := SessionOf(T);
    if (i >= 0) and (Sessions[i].Id <> '') then
      Post(T, '', Status, Answer, END_WAIT_MS, 'DELETE');
  end;
  Sessions := nil;
end;

procedure StartProgram;
var
  P: TProcess;
  Exe: string;
begin
  Started := True;
  Exe := ExtractFilePath(ParamStrUTF8(0)) + 'tinyhexer.exe';
  if not StartIt or not FileExists(Exe) then
    Exit;
  Log('starting ' + Exe);
  P := TProcess.Create(nil);
  try
    P.Executable := Exe;
    P.Options := [];
    P.InheritHandles := False;
    P.Execute;
  finally
    P.Free; // the program keeps running
  end;
end;

// what list_instances says
function ListText(const List: TMcpInstances): string;
var
  Editors: array of string;
  Status, i: Integer;
begin
  Editors := nil;
  SetLength(Editors, Length(List));
  for i := 0 to High(List) do
    if (Post(List[i], '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_editors"}}',
      Status, Editors[i], LIST_WAIT_MS) <> prAnswer) or (Status <> 200) then
      Editors[i] := '';
  Result := McpInstanceList(List, Chosen, Editors);
end;

// posts a message to the right instance and starts Tiny Hexer if none runs;
// a message is sent again only when it surely did not run (no connection or
// refused key), never after a broken connection (a save would run twice)
function Send(const Body: string; IsCall: Boolean; out Status: Integer; out Answer: string): TPostResult;
var
  T: QWord;
  List: TMcpInstances;
  Index: Integer;
  Refused: Boolean;
  Client: string;
begin
  Result := prNoServer;
  Status := 0;
  Answer := '';
  Refused := False;
  if McpIsInitialize(Body, Client) then
  begin
    Disconnect;
    Hello := Body;
  end;
  T := GetTickCount64;
  repeat
    List := Running;
    case McpPick(List, Chosen, IsCall, Index) of
      mpAsk:
        begin
          Status := 200;
          Answer := McpToolAnswer(Body, McpAskText(Chosen, ListText(List)), True);
          Exit(prAnswer);
        end;
      mpNone:
        begin
          Chosen := 0;
          if not Started then
            StartProgram;
        end;
      mpFound:
        begin
          // started later, or another one than before: it does not know the client yet
          if IsCall and (Hello <> '') and (SessionOf(List[Index]) < 0) then
            Post(List[Index], Hello, Status, Answer);
          Result := Post(List[Index], Body, Status, Answer);
          // once more after a refused key: it may have changed just now
          if (Result = prLost) or (Result = prAnswer) and ((Status <> 401) or Refused) then
            Exit;
          Refused := Result = prAnswer;
        end;
    end;
    Sleep(300);
  until GetTickCount64 - T >= START_WAIT_MS;
end;

// the tools of the bridge; False: another tool
function BridgeTool(const Body, Name: string; Number: Integer): Boolean;
var
  List: TMcpInstances;
  Text, Answer: string;
  i: Integer;
begin
  Result := (Name = TOOL_LIST_INSTANCES) or (Name = TOOL_USE_INSTANCE);
  if not Result then
    Exit;
  List := Running;
  i := -1;
  if Name = TOOL_LIST_INSTANCES then
    Text := ListText(List)
  else
  begin
    i := McpIndexOfNumber(List, Number);
    if i >= 0 then
    begin
      Chosen := List[i].Pid;
      Text := Format('All further tool calls go to Tiny Hexer %d "%s".', [Number, List[i].Name]);
    end
    else
      Text := 'No Tiny Hexer with this number is running. Running now:' + LineEnding + ListText(List);
  end;
  Answer := McpToolAnswer(Body, Text, (Name = TOOL_USE_INSTANCE) and (i < 0));
  if Answer <> '' then
    WriteMessage(Answer);
end;

procedure Handle(const Line: string);
var
  Status: Integer;
  Answer: string;
  R: TPostResult;
  Name: string;
  Number: Integer;
  IsCall: Boolean;
begin
  if Trim(Line) = '' then
    Exit;
  IsCall := McpToolCall(Line, Name, Number);
  if IsCall and BridgeTool(Line, Name, Number) then
    Exit;
  R := Send(Line, IsCall, Status, Answer);
  if R = prLost then
  begin
    Log('connection lost');
    Answer := McpErrorForRequest(Line, 'The connection to Tiny Hexer broke off while the call ran. ' +
      'It may have been carried out: check the result before calling again.');
    if Answer <> '' then
      WriteMessage(Answer);
  end
  else if R = prAnswer then
  begin
    if (Status = 202) or (Trim(Answer) = '') then
      Exit;
    if Status <> 200 then
      Answer := McpErrorFromHttp(Line, Answer, Status)
    else if not IsCall then
      Answer := McpAddBridge(Answer);
    // a notification gets no line at all
    if Answer <> '' then
      WriteMessage(Answer);
  end
  else
  begin
    Log('no server');
    Answer := McpErrorForRequest(Line, 'Tiny Hexer is not reachable. Start Tiny Hexer and switch ' +
      'on "Tools > Settings > AI tools".');
    if Answer <> '' then
      WriteMessage(Answer);
  end;
end;

procedure Run;
var
  StdIn: THandleStream;
  Buf: array[0..65535] of Byte;
  N, i, Start: Integer;
  Pending: RawByteString;
begin
  StdIn := THandleStream.Create(GetStdHandle(STD_INPUT_HANDLE));
  StdOut := THandleStream.Create(GetStdHandle(STD_OUTPUT_HANDLE));
  try
    Pending := '';
    repeat
      N := StdIn.Read(Buf, SizeOf(Buf));
      if N <= 0 then
        Break;
      SetLength(Pending, Length(Pending) + N);
      Move(Buf, Pending[Length(Pending) - N + 1], N);
      Start := 1;
      for i := 1 to Length(Pending) do
        if Pending[i] = #10 then
        begin
          Handle(TrimRight(Copy(Pending, Start, i - Start)));
          Start := i + 1;
        end;
      Delete(Pending, 1, Start - 1);
    until False;
    if Pending <> '' then
      Handle(TrimRight(Pending));
    Disconnect;
  finally
    StdOut.Free;
    StdIn.Free;
  end;
end;

var
  i: Integer;
begin
  i := 1;
  while i <= ParamCount do
  begin
    if SameText(ParamStrUTF8(i), '--settings') and (i < ParamCount) then
    begin
      SettingsDir := IncludeTrailingPathDelimiter(ParamStrUTF8(i + 1));
      Inc(i);
    end
    else if SameText(ParamStrUTF8(i), '--start') then
      StartIt := True;
    Inc(i);
  end;
  if SettingsDir = '' then
    SettingsDir := IncludeTrailingPathDelimiter(GetEnvironmentVariableUTF8('APPDATA')) +
      TH_SETTINGS_FOLDER + PathDelim;
  try
    Run;
  except
    on E: Exception do
    begin
      Log(E.Message);
      ExitCode := 1;
    end;
  end;
end.
