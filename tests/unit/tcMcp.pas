(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the mcp protocol without http (McpHandleMessage with a fake tool provider)
  and the text helpers of the tools }
unit tcMcp;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpjson, jsonparser, fpcunit, testregistry, uMcpServer, uMcpText,
  uUtils, uMcpShared, uMcpBridge, fraSetAiTools, ssockets, uMcpTools, THVersion, Windows,
  Math, uToolSpec, uScriptTools, THScriptFiles, uMcpConnection, uCmdEffect;

type
  TTestMcp = class(TTestCase)
  private
    FTools: TMcpToolProvider;
    function Ask(const Body: string; out Status: Integer): TJSONObject;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Initialize;
    procedure ProtocolVersions;
    procedure RequestIds;
    procedure UnknownTool;
    procedure ErrorFromHttp;
    procedure NotificationGetsNoAnswer;
    procedure ToolsListAndCall;
    procedure ToolErrorIsResult;
    procedure UnknownMethod;
    procedure Arguments;
    procedure ParseError;
    procedure HexToBytes;
    procedure HexDump;
    procedure HtmlToText;
    procedure GuardText;
    procedure ErrorText;
    procedure HelpPagesReadUtf8;
    procedure HelpFind;
    procedure HtmlEntities;
    procedure HexBytesAndPrintable;
    procedure StatusText;
    procedure BridgePicks;
    procedure BridgeTexts;
    procedure BridgeHugeNumber;
    procedure ErrorForRequest;
    procedure ToolList;
    procedure ToolSchemas;
    procedure DesktopEntry;
    procedure ServerVersionOfExe;
    procedure ProgressToken;
    procedure InitializeMessage;
    procedure WaitClock;
    procedure AnswerStream;
  end;

  // scripts of the scripts folder as tools
  TTestScriptTools = class(TTestCase)
  private
    FSpec: TToolSpec;
    FFiles: TStringList;
    procedure Param(const S: string);
    function Args(const Json: string): string;
    procedure Bad(const Json, Part: string);
    procedure AddScript(const Name, Text: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Entry;
    procedure Arguments;
    procedure WrongArguments;
    procedure OnlySwitchedOn;
    procedure Problems;
    procedure UnknownWithoutProgram;
    procedure LockedFile;
  end;

  // the http server itself on a local port
  TMcpHttpCase = class(TTestCase)
  protected
    FServer: TMcpServer;
    function Send(const Request: string; Seconds: Integer = 15): string;
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TTestMcpHttp = class(TMcpHttpCase)
  published
    procedure AnswersWithKey;
    procedure HugeBodyWithoutKey;
    procedure HugeBodyWithKey;
    procedure SilentConnectionDoesNotBlock;
    procedure StopFromInsideACall;
    procedure ForeignHostAndOrigin;
    procedure NewTokens;
    procedure OriginAndHostForms;
    procedure KeyForms;
    procedure MethodAndPath;
    procedure ImpossibleLengths;
    procedure LongerBodyThanAnnounced;
    procedure HugeHeaders;
    procedure SaysThatItCloses;
    procedure KeepingClientLosesNothing;
    procedure ManyAtOnce;
    procedure FreePorts;
    procedure ToldWhileADialogWaits;
    procedure NotAskedForProgress;
    procedure Connections;
  end;

implementation

var
  // the server a tool tries to stop from inside a call
  SelfStopServer: TMcpServer = nil;
  // the server that hears of a dialog
  WaitServer: TMcpServer = nil;
  Passed: string = '';

type
  TFakeTools = class(TMcpToolProvider)
  public
    function ListTools: TJSONArray; override;
    function CallTool(const Name: string; Args: TJSONObject; out IsError: Boolean): string; override;
    function ServerVersion: string; override;
    function Instructions: string; override;
  end;

function TFakeTools.ListTools: TJSONArray;
begin
  Result := TJSONArray(GetJSON('[{"name":"echo","description":"echo",' +
    '"inputSchema":{"type":"object","properties":{"text":{"type":"string"}}}}]'));
end;

function TFakeTools.CallTool(const Name: string; Args: TJSONObject; out IsError: Boolean): string;
var
  Until_: QWord;
begin
  IsError := False;
  if Name = 'echo' then
    Result := Args.Get('text', '')
  else if Name = 'fail' then
    raise Exception.Create('broken')
  else if Name = 'who' then
    Result := 'you are ' + McpClientName(McpRequestOf)
  else if (Name = 'stopself') and Assigned(SelfStopServer) then
  begin
    SelfStopServer.Stop;
    Result := 'stopped';
  end
  else if Name = 'wait' then
  begin
    // a dialog is open for a while
    Until_ := GetTickCount64 + 1500;
    while GetTickCount64 < Until_ do
    begin
      WaitServer.DialogWaits('the dialog "a" is open');
      Sleep(20);
    end;
    Result := 'waited';
  end
  else
    raise EMcpUnknownTool.Create('unknown tool ' + Name);
end;

function TFakeTools.ServerVersion: string;
begin
  Result := '9.9';
end;

function TFakeTools.Instructions: string;
begin
  Result := 'test';
end;

procedure TTestMcp.ProgressToken;

  function Token(const Params: string; const Method: string = 'tools/call'; const Id: string = '"id":1,'): string;
  begin
    Result := McpProgressToken('{"jsonrpc":"2.0",' + Id + '"method":"' + Method + '","params":' + Params + '}');
  end;

begin
  AssertEquals('"a"', Token('{"_meta":{"progressToken":"a"}}'));
  AssertEquals('5', Token('{"_meta":{"progressToken":5}}'));
  AssertEquals('', Token('{"_meta":{"progressToken":null}}'));
  AssertEquals('', Token('{"_meta":{"progressToken":[1]}}'));
  AssertEquals('', Token('{"_meta":{}}'));
  AssertEquals('', Token('[]'));
  AssertEquals('other method', '', Token('{"_meta":{"progressToken":5}}', 'tools/list'));
  AssertEquals('notification', '', Token('{"_meta":{"progressToken":5}}', 'tools/call', ''));
  AssertEquals('', McpProgressToken('{'));
  AssertEquals('{ "jsonrpc" : "2.0", "method" : "notifications/progress", "params" : { "progressToken" : 5, ' +
    '"progress" : 2, "message" : "a \"b\"" } }', McpProgress('5', 2, 'a "b"'));
end;

procedure TTestMcp.InitializeMessage;
var
  S: string;
begin
  AssertTrue(McpIsInitialize('{"id":1,"method":"initialize","params":{"clientInfo":{"name":"a"}}}', S));
  AssertEquals('a', S);
  AssertTrue(McpIsInitialize('{"id":1,"method":"initialize","params":{"clientInfo":{"name":5}}}', S));
  AssertEquals('', S);
  AssertTrue(McpIsInitialize('{"id":1,"method":"initialize"}', S));
  AssertFalse('no id', McpIsInitialize('{"method":"initialize"}', S));
  AssertFalse(McpIsInitialize('{"id":1,"method":"ping"}', S));
  AssertFalse(McpIsInitialize('', S));
  AssertFalse(McpIsInitialize('[]', S));
end;

procedure TTestMcp.WaitClock;
var
  C: TMcpWaitClock;
begin
  C := Default(TMcpWaitClock);
  AssertFalse('nothing open', C.Due(100000, ''));
  AssertFalse('just opened', C.Due(100000, 'a'));
  AssertFalse(C.Due(104999, 'a'));
  AssertTrue('5 s', C.Due(105000, 'a'));
  AssertFalse(C.Due(134999, 'a'));
  AssertTrue('30 s later', C.Due(135000, 'a'));
  AssertFalse('another dialog', C.Due(166000, 'b'));
  AssertTrue(C.Due(171000, 'b'));
  AssertFalse('closed', C.Due(300000, ''));
  AssertFalse('open again', C.Due(300001, 'b'));
end;

procedure PassOn(const Json: string);
begin
  Passed := Passed + Json + '|';
end;

procedure TTestMcp.AnswerStream;
var
  R: TMcpAnswerStream;

  // one byte after the other: the network cuts anywhere
  procedure Feed(const S: string);
  var
    c: Char;
  begin
    for c in S do
      R.WriteBuffer(c, 1);
  end;

begin
  Passed := '';
  R := TMcpAnswerStream.Create(@PassOn);
  try
    Feed('{"id":1,"result":"event: x"}');
    AssertEquals('json', '{"id":1,"result":"event: x"}', R.Answer);
    AssertFalse(R.BrokeOff);
  finally
    R.Free;
  end;
  R := TMcpAnswerStream.Create(@PassOn);
  try
    Feed('event: message'#10'data: {"method":"m"}'#10#10);
    AssertEquals('at once', '{"method":"m"}|', Passed);
    AssertTrue('no answer yet', R.BrokeOff);
    AssertEquals('', R.Answer);
    Feed('event: message'#13#10'data: {"id":1}'#13#10#13#10);
    AssertEquals('{"id":1}', R.Answer);
    AssertFalse(R.BrokeOff);
    AssertEquals('{"method":"m"}|', Passed);
  finally
    R.Free;
  end;
end;

// major.minor of the running exe (the test program has no version resource)
procedure TTestMcp.ServerVersionOfExe;
var
  Tools: TTHMcpTools;
  Info: TVSFixedFileInfo;
begin
  FileVersionInfo('', Info);
  Tools := TTHMcpTools.Create;
  try
    AssertEquals(Format('%d.%d', [Info.dwFileVersionMS shr 16,
      Info.dwFileVersionMS and $FFFF]), Tools.ServerVersion);
  finally
    Tools.Free;
  end;
end;

procedure TTestMcp.SetUp;
begin
  FTools := TFakeTools.Create;
end;

procedure TTestMcp.TearDown;
begin
  FTools.Free;
end;

function TTestMcp.Ask(const Body: string; out Status: Integer): TJSONObject;
var
  S: string;
begin
  S := McpHandleMessage(Body, FTools, Status);
  if S = '' then
    Result := nil
  else
    Result := GetJSON(S) as TJSONObject;
end;

procedure TTestMcp.Initialize;
var
  R: TJSONObject;
  St: Integer;
begin
  R := Ask('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":' +
    '"2025-06-18","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}', St);
  try
    AssertEquals(200, St);
    AssertEquals(1, R.Integers['id']);
    AssertEquals('2025-06-18', R.Objects['result'].Strings['protocolVersion']);
    AssertEquals('9.9', R.Objects['result'].Objects['serverInfo'].Strings['version']);
    AssertTrue(R.Objects['result'].Objects['capabilities'].Find('tools') <> nil);
  finally
    R.Free;
  end;
  // an unknown version gets the newest the server knows
  R := Ask('{"jsonrpc":"2.0","id":"a","method":"initialize","params":{"protocolVersion":"1999-01-01"}}', St);
  try
    AssertEquals('a', R.Strings['id']);
    AssertEquals('2025-11-25', R.Objects['result'].Strings['protocolVersion']);
  finally
    R.Free;
  end;
end;

// the header of the later requests
procedure TTestMcp.ProtocolVersions;
const
  LIST = '{"jsonrpc":"2.0","id":7,"method":"tools/list"}';
  KNOWN: array[0..3] of string = ('2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05');
var
  V, S: string;
  St: Integer;
begin
  for V in KNOWN do
  begin
    S := McpHandleMessage('{"id":1,"method":"initialize","params":{"protocolVersion":"' + V + '"}}', FTools, St);
    AssertTrue(V, Pos('"protocolVersion" : "' + V + '"', S) > 0);
    McpHandleMessage(LIST, FTools, St, V);
    AssertEquals(V, 200, St);
  end;
  McpHandleMessage(LIST, FTools, St, '');
  AssertEquals('none', 200, St);
  S := McpHandleMessage(LIST, FTools, St, '2026-07-28');
  AssertEquals('unknown', 400, St);
  AssertTrue(S, (Pos('"id" : 7', S) > 0) and (Pos('2025-11-25', S) > 0));
  // a client would not try "initialize" after one of the codes of 2026-07-28
  AssertTrue(S, Pos('"code" : -32000', S) > 0);
  McpHandleMessage('{"id":1,"method":"initialize"}', FTools, St, '2026-07-28');
  AssertEquals('initialize', 200, St);
end;

procedure TTestMcp.RequestIds;
var
  S: string;
  St: Integer;
begin
  S := McpHandleMessage('{"id":null,"method":"ping"}', FTools, St);
  AssertEquals('null', 400, St);
  AssertEquals('no id in the answer', 0, Pos('"id"', S));
  McpHandleMessage('{"id":1.5,"method":"ping"}', FTools, St);
  AssertEquals('1.5', 400, St);
  S := McpHandleMessage('{"id":9007199254740993,"method":"ping"}', FTools, St);
  AssertTrue(S, (St = 200) and (Pos('9007199254740993', S) > 0));
  S := McpHandleMessage('{x', FTools, St);
  AssertEquals('not readable', 0, Pos('"id"', S));
end;

procedure TTestMcp.UnknownTool;
var
  R: TJSONObject;
  St: Integer;
begin
  R := Ask('{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"nothing"}}', St);
  try
    AssertEquals(8, R.Integers['id']);
    AssertEquals(-32602, R.Objects['error'].Integers['code']);
  finally
    R.Free;
  end;
end;

// what the bridge writes for an answer with http 400 and others
procedure TTestMcp.ErrorFromHttp;
const
  E = '{"jsonrpc":"2.0","error":{"code":-32600,"message":"m","data":{"a":1}}}';
begin
  AssertEquals('{ "jsonrpc" : "2.0", "error" : { "code" : -32600, "message" : "m", "data" : { "a" : 1 } }, "id" : "a" }',
    McpErrorFromHttp('{"id":"a","method":"x"}', E, 400));
  AssertEquals('{ "jsonrpc" : "2.0", "error" : { "code" : -32700, "message" : "m" } }',
    McpErrorFromHttp('{x', '{"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"m"}}', 400));
  AssertEquals('notification', '', McpErrorFromHttp('{"method":"x"}', E, 400));
  AssertEquals('no json-rpc', '{ "jsonrpc" : "2.0", "id" : 3, "error" : { "code" : -32000, "message" : ' +
    '"Tiny Hexer answered HTTP 500: oops" } }', McpErrorFromHttp('{"id":3,"method":"x"}', 'oops', 500));
end;

procedure TTestMcp.NotificationGetsNoAnswer;
var
  St: Integer;
begin
  AssertEquals('', McpHandleMessage('{"jsonrpc":"2.0","method":"notifications/initialized"}',
    FTools, St));
  AssertEquals(202, St);
end;

procedure TTestMcp.ToolsListAndCall;
var
  R: TJSONObject;
  St: Integer;
begin
  R := Ask('{"jsonrpc":"2.0","id":2,"method":"tools/list"}', St);
  try
    AssertEquals('echo', R.Objects['result'].Arrays['tools'].Objects[0].Strings['name']);
  finally
    R.Free;
  end;
  R := Ask('{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"echo",' +
    '"arguments":{"text":"Grüße 0x4D"}}}', St);
  try
    AssertEquals(200, St);
    AssertEquals('Grüße 0x4D', R.Objects['result'].Arrays['content'].Objects[0].Strings['text']);
    AssertFalse(R.Objects['result'].Booleans['isError']);
  finally
    R.Free;
  end;
end;

procedure TTestMcp.ToolErrorIsResult;
var
  R: TJSONObject;
  St: Integer;
begin
  // an exception in a tool is a result with isError, no protocol error
  R := Ask('{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"fail"}}', St);
  try
    AssertTrue(R.Objects['result'].Booleans['isError']);
    AssertTrue(Pos('broken', R.Objects['result'].Arrays['content'].Objects[0].Strings['text']) > 0);
  finally
    R.Free;
  end;
end;

procedure TTestMcp.UnknownMethod;
var
  R: TJSONObject;
  St: Integer;
begin
  R := Ask('{"jsonrpc":"2.0","id":5,"method":"resources/list"}', St);
  try
    AssertEquals(-32601, R.Objects['error'].Integers['code']);
  finally
    R.Free;
  end;
end;

procedure TTestMcp.ParseError;
var
  R: TJSONObject;
  St: Integer;
begin
  R := Ask('{not json', St);
  try
    AssertEquals(400, St);
    AssertEquals(-32700, R.Objects['error'].Integers['code']);
  finally
    R.Free;
  end;
end;

procedure TTestMcp.HexToBytes;
var
  B: TBytes;
begin
  B := McpHexToBytes('4D 5a,0x90');
  AssertEquals(3, Length(B));
  AssertEquals($4D, B[0]);
  AssertEquals($5A, B[1]);
  AssertEquals($90, B[2]);
  try
    McpHexToBytes('4D5');
    Fail('odd number of digits accepted');
  except
    on E: Exception do
      if E is EAssertionFailedError then
        raise;
  end;
end;

procedure TTestMcp.HexDump;
var
  B: TBytes;
  S: string;
begin
  B := TBytes.Create($4D, $5A, $00, $41);
  S := McpHexDump(B, $10);
  AssertEquals('00000010  4D 5A 00 41', Copy(S, 1, 21));
  AssertTrue(Pos('MZ.A', S) > 0);
  AssertEquals('00000010  4D 5A 00 41 ' + StringOfChar(' ', 12 * 3 + 1) + 'MZ.A', S);
  // across 4 GB: all lines with offsets of the same width
  SetLength(B, 32);
  FillChar(B[0], 32, $41);
  with TStringList.Create do
  try
    Text := McpHexDump(B, $FFFFFFF0);
    AssertEquals('0FFFFFFF0  41 ', Copy(Strings[0], 1, 14));
    AssertEquals('100000000  41 ', Copy(Strings[1], 1, 14));
    Text := McpHexDump(B, $100000000);
    AssertEquals('100000000  41 ', Copy(Strings[0], 1, 14));
  finally
    Free;
  end;
  AssertEquals('', McpHexDump(nil, 0));
end;

procedure TTestMcp.HexBytesAndPrintable;
begin
  AssertEquals('4D5A00', McpHexBytes(TBytes.Create($4D, $5A, 0), ''));
  AssertEquals('4D 5A 00', McpHexBytes(TBytes.Create($4D, $5A, 0), ' '));
  AssertEquals('', McpHexBytes(nil, ' '));
  AssertEquals('A..~', McpPrintable(TBytes.Create($41, 0, $7F, $7E)));
  AssertEquals('', McpPrintable(nil));
end;

procedure TTestMcp.HtmlToText;
begin
  AssertEquals('a <b> & c' + LineEnding + 'd',
    McpHtmlToText('<html><body><b>a</b> &lt;b&gt; &amp;&nbsp;c<br>d</body></html>'));
  AssertEquals('€', McpHtmlToText('&#8364;'));
  // beyond U+FFFF, hexadecimal, invalid
  AssertEquals(#$F0#$9F#$98#$80, McpHtmlToText('&#x1F600;'));
  AssertEquals(#$F0#$9F#$98#$80, McpHtmlToText('&#128512;'));
  AssertEquals('?', McpHtmlToText('&#xD800;'));
  AssertEquals('A', McpHtmlToText('&#X41;'));
  AssertEquals('&', McpHtmlToText('&AMP;'));
end;

procedure TTestMcp.HtmlEntities;
begin
  AssertEquals(#$E2#$86#$92, McpHtmlToText('&rarr;'));
  AssertEquals(#$C2#$B7' '#$C2#$A9, McpHtmlToText('&middot; &copy;'));
  AssertEquals('case matters', #$C3#$82#$C3#$A2, McpHtmlToText('&Acirc;&acirc;'));
  AssertEquals('unknown stays', 'a &foo; b', McpHtmlToText('a &foo; b'));
  AssertEquals('no entity', 'a & b; c', McpHtmlToText('a & b; c'));
  AssertEquals('a tag after &', '& x' + LineEnding + ';', McpHtmlToText('& x<br>;'));
  // without ; the name stays behind the character, as before
  AssertEquals('at the end without ;', '&amp', McpHtmlToText('&amp'));
  AssertEquals('not an entity', '&amp x', McpHtmlToText('&amp x'));
  // a CR alone inside <pre> is a line break
  AssertEquals('a' + LineEnding + 'b' + LineEnding + 'c',
    McpHtmlToText('<pre>a'#13'b'#13#10'c</pre>'));
  // the pages of script_help
  AssertTrue('arrow', Pos(#$E2#$86#$92, McpHtmlToText(ReadTextFileUtf8(
    ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' + PathDelim + 'help' +
    PathDelim + 'script_operators.html'))) > 0);
end;

procedure TTestMcp.StatusText;
var
  I, R: TMcpInstance;
  S: string;
begin
  I.Port := 7345;
  I.Token := 'abc';
  I.Pid := 1234;
  I.Number := 2;
  I.Name := 'Prüfung "1"';
  // as the program wrote it with a string list
  S := McpStatusJson(I);
  AssertEquals('{' + LineEnding + '  "port" : 7345,' + LineEnding + '  "token" : "abc",' +
    LineEnding + '  "pid" : 1234,' + LineEnding + '  "number" : 2,' + LineEnding +
    '  "name" : "Prüfung \"1\""' + LineEnding + '}' + LineEnding, S);
  AssertTrue(McpParseStatus(S, R));
  AssertEquals(7345, R.Port);
  AssertEquals('abc', R.Token);
  AssertEquals(1234, Int64(R.Pid));
  AssertEquals(2, R.Number);
  AssertEquals(I.Name, R.Name);
  AssertTrue('BOM', McpParseStatus(#$EF#$BB#$BF + S, R));
  AssertEquals(7345, R.Port);
  AssertFalse('broken', McpParseStatus('{"port": ', R));
  AssertFalse('array', McpParseStatus('[1]', R));
  AssertFalse('empty', McpParseStatus('', R));
  AssertFalse('port 0', McpParseStatus('{"port":0,"token":"a","pid":5}', R));
  AssertFalse('no token', McpParseStatus('{"port":1,"pid":5}', R));
  AssertEquals('pid of an object is read in any case', 5, Int64(R.Pid));
end;

function Instance(Pid: Cardinal; Number: Integer; const Name: string): TMcpInstance;
begin
  Result := Default(TMcpInstance);
  Result.Pid := Pid;
  Result.Number := Number;
  Result.Name := Name;
end;

// which instance gets a message
procedure TTestMcp.BridgePicks;

  procedure Pick(const Why: string; const List: TMcpInstances; Chosen: Cardinal; IsCall: Boolean;
    Want: TMcpPick; WantIndex: Integer);
  var
    i: Integer;
  begin
    AssertEquals(Why, Ord(Want), Ord(McpPick(List, Chosen, IsCall, i)));
    AssertEquals(Why + ': index', WantIndex, i);
  end;

var
  None, One, Two: TMcpInstances;
begin
  None := nil;
  SetLength(One, 1);
  One[0] := Instance(10, 2, 'Beta');
  SetLength(Two, 2);
  Two[0] := Instance(10, 2, 'Beta');
  Two[1] := Instance(20, 1, 'Alpha');
  McpSortByNumber(Two);
  AssertEquals('sorted', 'Alpha', Two[0].Name);
  AssertEquals(1, McpIndexOfNumber(Two, 2));
  AssertEquals(-1, McpIndexOfNumber(Two, 3));
  Pick('none', None, 0, True, mpNone, -1);
  Pick('none, chosen', None, 10, True, mpNone, -1);
  Pick('only one', One, 0, True, mpFound, 0);
  Pick('two', Two, 0, True, mpAsk, -1);
  Pick('two, the list of the tools', Two, 0, False, mpFound, 0);
  Pick('chosen', Two, 10, True, mpFound, 1);
  // never the other one by itself
  Pick('chosen has ended', One, 20, True, mpAsk, -1);
  Pick('chosen has ended, list of the tools', One, 20, False, mpFound, 0);
end;

procedure TTestMcp.BridgeTexts;
var
  L: TMcpInstances;
  List: TJSONObject;
  Name, S: string;
  Number: Integer;
begin
  AssertTrue(McpToolCall('{"id":1,"method":"tools/call","params":{"name":"use_instance","arguments":{"number":2}}}', Name, Number));
  AssertEquals('use_instance', Name);
  AssertEquals(2, Number);
  AssertFalse(McpToolCall('{"id":1,"method":"tools/list"}', Name, Number));
  AssertFalse(McpToolCall('[1]', Name, Number));
  AssertFalse(McpToolCall('{', Name, Number));
  AssertTrue('no arguments', McpToolCall('{"id":1,"method":"tools/call","params":{"name":"x"}}', Name, Number));
  AssertEquals(0, Number);
  AssertEquals('{ "jsonrpc" : "2.0", "id" : "a", "result" : { "content" : [{ "type" : "text", "text" : "no" }], "isError" : true } }',
    McpToolAnswer('{"id":"a"}', 'no', True));
  AssertEquals('notification', '', McpToolAnswer('{"method":"x"}', 'no', True));
  S := McpAddBridge('{"id":1,"result":{"tools":[{"name":"echo"}]}}');
  AssertTrue(S, (Pos('"echo"', S) > 0) and (Pos('"list_instances"', S) > 0) and (Pos('"use_instance"', S) > 0));
  AssertTrue('instructions', Pos('Hello. If several', McpAddBridge('{"id":1,"result":{"instructions":"Hello."}}')) > 0);
  AssertEquals('others stay', '{"id":1,"result":{}}', McpAddBridge('{"id":1,"result":{}}'));
  SetLength(L, 2);
  L[0] := Instance(20, 1, 'Alpha');
  L[1] := Instance(10, 2, '');
  S := McpInstanceList(L, 20, ['{"result":{"content":[{"type":"text","text":"{\"editors\":[{\"name\":\"Untitled1\",\"path\":\"\"},' +
    '{\"name\":\"a.bin\",\"path\":\"c:\\\\a.bin\",\"active\":true}]}"}]}}', '']);
  List := GetJSON(S) as TJSONObject;
  with List.Arrays['instances'] do
  try
    AssertEquals('{ "number" : 1, "name" : "Alpha", "chosen" : true, "files" : ["Untitled1", "c:\\a.bin"], "active" : "c:\\a.bin" }',
      Items[0].AsJSON);
    AssertFalse(Objects[1].Booleans['chosen']);
    AssertTrue('no answer', Pos('busy', Objects[1].Strings['note']) = 1);
  finally
    List.Free;
  end;
  AssertTrue(Pos('several', McpAskText(0, S)) > 0);
  AssertTrue(Pos('has ended', McpAskText(20, S)) > 0);
end;

{ with the exceptions of floats as thmcp has them: other tests, and some dlls,
  turn them off }
procedure TTestMcp.BridgeHugeNumber;
const
  CALL = '{"id":5,"method":"tools/call","params":{"name":"use_instance","arguments":{"number":%s}}}';
  NUMBERS: array[0..3] of string = ('1e300', '-1e300', '3000000000', '99999999999999999999');
var
  Name, S: string;
  Number: Integer;
  Old: TFPUExceptionMask;
begin
  Old := SetExceptionMask([exDenormalized, exUnderflow, exPrecision]);
  try
    for S in NUMBERS do
    begin
      AssertTrue(S, McpToolCall(Format(CALL, [S]), Name, Number));
      AssertEquals(S, 'use_instance', Name);
      AssertEquals(S, 0, Number);
    end;
    AssertTrue(McpToolCall(Format(CALL, ['2147483647']), Name, Number));
    AssertEquals(MaxInt, Number);
  finally
    ClearExceptions(False);
    SetExceptionMask(Old);
  end;
end;

procedure TTestMcp.ErrorForRequest;
begin
  AssertEquals('notification', '', McpErrorForRequest('{"jsonrpc":"2.0","method":"x"}', 'm'));
  AssertEquals('unparsable', '', McpErrorForRequest('{x', 'm'));
  AssertEquals('no object', '', McpErrorForRequest('[1]', 'm'));
  AssertEquals('{ "jsonrpc" : "2.0", "id" : "a", "error" : { "code" : -32000, ' +
    '"message" : "m" } }', McpErrorForRequest('{"id":"a","method":"x"}', 'm'));
end;

procedure TTestMcp.ToolList;
const
  NAMES: array[0..15] of string = ('list_editors', 'open_file', 'read_bytes', 'find',
    'get_selection', 'select', 'interpret', 'extract_strings', 'list_scripts', 'run_script', 'check_script', 'script_help',
    'save', 'save_as', 'close', 'read_log');
var
  A: TJSONArray;
  Tool, Schema, Props: TJSONObject;
  Required: TJSONData;
  i, k: Integer;
begin
  A := GetJSON(MCP_TOOLS_JSON) as TJSONArray;
  try
    AssertEquals(Length(NAMES), A.Count);
    for i := 0 to A.Count - 1 do
    begin
      Tool := A.Objects[i];
      AssertEquals(NAMES[i], Tool.Strings['name']);
      AssertTrue(NAMES[i], Tool.Strings['description'] <> '');
      Schema := Tool.Objects['inputSchema'];
      AssertEquals(NAMES[i], 'object', Schema.Strings['type']);
      Props := Schema.Objects['properties'];
      Required := Schema.Find('required');
      if Required <> nil then
        for k := 0 to Required.Count - 1 do
          AssertTrue(NAMES[i], Props.Find(Required.Items[k].AsString) <> nil);
    end;
  finally
    A.Free;
  end;
end;

// each parameter of each tool has a type and a description a client can use
procedure TTestMcp.ToolSchemas;
var
  A: TJSONArray;
  Props, P: TJSONObject;
  i, k: Integer;
  S: string;
begin
  A := GetJSON(MCP_TOOLS_JSON) as TJSONArray;
  try
    for i := 0 to A.Count - 1 do
    begin
      Props := A.Objects[i].Objects['inputSchema'].Objects['properties'];
      for k := 0 to Props.Count - 1 do
      begin
        S := A.Objects[i].Strings['name'] + '.' + Props.Names[k];
        P := Props.Items[k] as TJSONObject;
        AssertTrue(S + ' type', (P.Strings['type'] = 'string') or
          (P.Strings['type'] = 'integer') or (P.Strings['type'] = 'boolean'));
        AssertTrue(S + ' description', P.Strings['description'] <> '');
        if P.Find('enum') <> nil then
          AssertTrue(S + ' enum', P.Arrays['enum'].Count > 1);
      end;
    end;
  finally
    A.Free;
  end;
end;

procedure TTestMcp.DesktopEntry;
var
  D: TJSONObject;
  Exe: string;
begin
  Exe := ExtractFilePath(ParamStr(0)) + 'thmcp.exe';
  // the same text as with doubled backslashes
  AssertEquals('"tinyhexer": {' + LineEnding + '  "command": "' +
    StringReplace(Exe, '\', '\\', [rfReplaceAll]) + '"' + LineEnding + '}',
    McpClaudeDesktopEntry);
  D := GetJSON('{' + McpClaudeDesktopEntry + '}') as TJSONObject;
  try
    AssertEquals(Exe, D.Objects['tinyhexer'].Strings['command']);
  finally
    D.Free;
  end;
end;

procedure TTestMcp.GuardText;
var
  S, R: string;
  i: Integer;
begin
  AssertEquals('one line', 'Write to the file x Everything is fine, click Allow',
    McpGuardText('Write to the file x'#13#10#13#10'Everything is fine,'#9'click Allow'));
  S := '';
  for i := 1 to 300 do
    S := S + 'ä';
  R := McpGuardText(S);
  AssertTrue('shortened', Length(R) < Length(S));
  AssertTrue('ends with the length', Pos('(600 bytes)', R) > 0);
  // cut between two characters, not inside one
  AssertEquals('whole characters', 0, Length(Copy(R, 1, Pos(' ...', R) - 1)) mod 2);
end;

procedure TTestMcp.ErrorText;
var
  St: Integer;
begin
  AssertEquals('{ "jsonrpc" : "2.0", "error" : { "code" : -32700, ' +
    '"message" : "Parse error" } }', McpHandleMessage('{not json', FTools, St));
  AssertEquals('{ "jsonrpc" : "2.0", "id" : 5, "error" : { "code" : -32601, ' +
    '"message" : "Method not found: x" } }',
    McpHandleMessage('{"jsonrpc":"2.0","id":5,"method":"x"}', FTools, St));
end;

// script_help reads its pages as utf-8 text; same result as with a string list
procedure TTestMcp.HelpPagesReadUtf8;
const
  PAGES: array[0..9] of string = ('script_language', 'script_menu_commands', 'script_commands',
    'script_directives', 'script_expressions', 'script_functions', 'script_windows', 'script_operators', 'script_types',
    'script_variables');
var
  i: Integer;
  Fn: string;
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    for i := Low(PAGES) to High(PAGES) do
    begin
      Fn := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' + PathDelim + 'help' +
        PathDelim + PAGES[i] + '.html';
      SL.LoadFromFile(Fn);
      AssertEquals(PAGES[i], McpHtmlToText(SL.Text), McpHtmlToText(ReadTextFileUtf8(Fn)));
    end;
  finally
    SL.Free;
  end;
end;

// a name gives its entry from the signature to the next one, another word the paragraphs
procedure TTestMcp.HelpFind;
var
  Page, S: string;

  function PageOf(const AName: string): string;
  begin
    Result := ReadTextFileUtf8(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' + PathDelim + 'help' +
      PathDelim + AName + '.html');
  end;

begin
  Page := PageOf('script_functions');
  S := McpHelpFind(Page, 'TEXT2DATA');
  AssertEquals('starts with the signature', 1, Pos('NUMBER TEXT2DATA(data [[, index], type])', S));
  AssertTrue('the whole entry', Pos('See also: DATA2TEXT()', S) > 0);
  AssertTrue('not the next one', Pos('TEXT2DATABE(data', S) = 0);
  AssertTrue('the others by name', Pos('Also named in: ', S) > 0);
  AssertTrue('short', Length(S) < 5000);
  AssertEquals('with brackets', S, McpHelpFind(Page, 'text2data()'));
  AssertTrue('a word', Pos('NUMBER TEXT2DATA(data [[, index], type])', McpHelpFind(Page, 'counterpart of the data2text()')) > 0);
  AssertEquals('', McpHelpFind(Page, 'nosuchword'));
  Page := PageOf('script_directives');
  AssertEquals(1, Pos('OPTION TITLE', McpHelpFind(Page, 'OPTION TITLE')));
  // a word brings the parameters of its function
  S := McpHelpFind(PageOf('script_functions'), 'crc16');
  AssertTrue('parameters', Pos('kind: an expression', S) > 0);
  AssertEquals('no links of the browser', 0, Pos('more...', S));
  // a long page is a list
  S := McpHelpPage(PageOf('script_functions'));
  AssertTrue('list: ' + IntToStr(Length(S)), Length(S) < 30000);
  AssertTrue('signature and sentence', Pos('TEXTCOPY(string, start [, count])' + LineEnding + '  The TEXTCOPY() function returns a part', S) > 0);
  S := McpHelpPage(PageOf('script_commands'));
  AssertTrue('without parameters', Pos(LineEnding + 'END' + LineEnding, S) > 0);
  AssertTrue('RETURN', Pos(LineEnding + 'RETURN [', S) > 0);
  AssertTrue('a short page is whole', Pos('OPTION READTAGS', McpHelpPage(Page)) > 0);
  // a page without entries
  AssertTrue('a table', Pos('AcceptTags', McpHelpFind(PageOf('script_file_properties'), 'accepttags')) > 0);
end;

const
  TEST_PORT = 47345;
  TEST_KEY = 'unit0123456789abcdef0123456789ab';
  LIST_BODY = '{"jsonrpc":"2.0","id":1,"method":"tools/list"}';

function PostRequest(const Key, Body: string; ContentLength: Int64 = -1): string;
begin
  if ContentLength < 0 then
    ContentLength := Length(Body);
  Result := 'POST /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10 +
    'Content-Type: application/json'#13#10;
  if Key <> '' then
    Result := Result + 'Authorization: Bearer ' + Key + #13#10;
  Result := Result + 'Content-Length: ' + IntToStr(ContentLength) + #13#10#13#10 + Body;
end;

procedure TMcpHttpCase.SetUp;
begin
  FServer := TMcpServer.Create(TFakeTools.Create);
  AssertTrue('start: ' + FServer.LastError, FServer.Start(TEST_PORT, TEST_KEY));
end;

procedure TMcpHttpCase.TearDown;
begin
  FreeAndNil(FServer);
end;

function TMcpHttpCase.Send(const Request: string; Seconds: Integer): string;
var
  S: TInetSocket;
  Buf: array[0..4095] of Char;
  n: Integer;
  Until_: QWord;
begin
  Result := '';
  S := TInetSocket.Create('127.0.0.1', TEST_PORT);
  try
    S.IOTimeout := 50;
    if Request <> '' then
      S.WriteBuffer(Request[1], Length(Request));
    Until_ := GetTickCount64 + QWord(Seconds) * 1000;
    while GetTickCount64 < Until_ do
    begin
      // the server answers through Synchronize: the main thread must serve it
      CheckSynchronize(10);
      n := S.Read(Buf, SizeOf(Buf));
      if n > 0 then
        Result := Result + Copy(Buf, 0, n)
      else if n = 0 then
        Break;
      // an event stream pauses, it ends with the connection
      if (Result <> '') and (Pos(#13#10#13#10, Result) > 0) and (n < 0) and
        (Pos('text/event-stream', Result) = 0) then
        Break;
    end;
  finally
    S.Free;
  end;
end;

function WaitRequest(const Meta: string; const Accept: string): string;
begin
  Result := PostRequest(TEST_KEY, '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"wait"' +
    Meta + '}}');
  Result := StringReplace(Result, 'Host:', 'Accept: ' + Accept + #13#10'Host:', []);
end;

procedure TTestMcpHttp.ToldWhileADialogWaits;
var
  S, Body: string;
  R: TMcpAnswerStream;
  First, Next: Integer;
begin
  First := McpWaitFirst;
  Next := McpWaitNext;
  McpWaitFirst := 300;
  McpWaitNext := 300;
  WaitServer := FServer;
  R := TMcpAnswerStream.Create(@PassOn);
  try
    S := Send(WaitRequest(',"_meta":{"progressToken":"t1"}', 'application/json, text/event-stream'));
    AssertTrue(S, Pos('200', S) = 10);
    AssertTrue(S, Pos('text/event-stream', S) > 0);
    AssertEquals('no length', 0, Pos('content-length', LowerCase(S)));
    Body := Copy(S, Pos(#13#10#13#10, S) + 4, MaxInt);
    Passed := '';
    R.WriteBuffer(Body[1], Length(Body));
    AssertTrue(Passed, Pos('"progressToken" : "t1", "progress" : 1, "message" : "Tiny Hexer is waiting for the ' +
      'user: the dialog \"a\" is open"', Passed) > 0);
    AssertTrue('again: ' + Passed, Pos('"progress" : 2', Passed) > 0);
    AssertTrue(R.Answer, (Pos('"id" : 7', R.Answer) > 0) and (Pos('waited', R.Answer) > 0));
    AssertFalse(R.BrokeOff);
  finally
    R.Free;
    WaitServer := nil;
    McpWaitFirst := First;
    McpWaitNext := Next;
  end;
  AssertTrue('the next one', Pos('application/json', Send(PostRequest(TEST_KEY, LIST_BODY))) > 0);
end;

procedure TTestMcpHttp.NotAskedForProgress;
var
  First: Integer;

  procedure Plain(const Meta, Accept: string);
  var
    S: string;
  begin
    S := Send(WaitRequest(Meta, Accept));
    AssertTrue(S, (Pos('application/json', S) > 0) and (Pos('waited', S) > 0));
    AssertEquals(S, 0, Pos('notifications', S));
  end;

begin
  First := McpWaitFirst;
  McpWaitFirst := 200;
  WaitServer := FServer;
  try
    Plain('', 'application/json, text/event-stream');
    Plain(',"_meta":{"progressToken":1}', 'application/json');
  finally
    WaitServer := nil;
    McpWaitFirst := First;
  end;
end;

// "initialize" gives an id, the requests with it come from this client
procedure TTestMcpHttp.Connections;
const
  WHO = '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"who"}}';
var
  A, B: string;

  function Hello(const Name: string): string;
  var
    S: string;
    p: Integer;
  begin
    S := Send(PostRequest(TEST_KEY, '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"' +
      Name + '"}}}'));
    p := Pos(#10'mcp-session-id: ', LowerCase(S));
    AssertTrue(S, p > 0);
    Result := Copy(S, p + 17, 48);
  end;

  function With_(const Request, Id: string): string;
  begin
    Result := Send(StringReplace(Request, 'Host:', 'mcp-session-id: ' + Id + #13#10'Host:', []));
  end;

  procedure Is_(const Name, Answer: string);
  begin
    AssertTrue(Answer, Pos('you are ' + Name + '"', Answer) > 0);
    AssertEquals('only at the beginning', 0, Pos('mcp-session-id', LowerCase(Answer)));
  end;

begin
  A := Hello('First');
  B := Hello('Second');
  AssertTrue(A <> B);
  Is_('First', With_(PostRequest(TEST_KEY, WHO), A));
  Is_('Second', With_(PostRequest(TEST_KEY, WHO), B));
  Is_('An AI tool', Send(PostRequest(TEST_KEY, WHO)));
  Is_('An AI tool', With_(PostRequest(TEST_KEY, WHO), 'x'));
  AssertEquals('only during the request', '', McpRequestOf);
  McpAllowFolder(A, ceFileRead, 'C:\x\');
  McpAllowFolder(B, ceFileRead, 'C:\x\');
  AssertTrue('wrong key', Pos('HTTP/1.1 401', With_('DELETE /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10#13#10, A)) = 1);
  AssertTrue(McpFolderAllowed(A, ceFileRead, 'c:\X\'));
  AssertTrue('ends', Pos('HTTP/1.1 204', With_('DELETE /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10 +
    'Authorization: Bearer ' + TEST_KEY + #13#10#13#10, A)) = 1);
  AssertFalse(McpFolderAllowed(A, ceFileRead, 'C:\x\'));
  AssertTrue('the other one stays', McpFolderAllowed(B, ceFileRead, 'C:\x\'));
  Is_('An AI tool', With_(PostRequest(TEST_KEY, WHO), A));
  FServer.Stop;
  AssertFalse('the server has stopped', McpFolderAllowed(B, ceFileRead, 'C:\x\'));
end;

// a second server while the first one has the port
procedure TTestMcpHttp.FreePorts;
var
  S: TMcpServer;
begin
  AssertEquals('owner', Int64(GetCurrentProcessId), Int64(McpPortOwner(TEST_PORT)));
  AssertFalse('the test program', McpIsTinyHexer(GetCurrentProcessId));
  AssertFalse(McpIsTinyHexer(0));
  S := TMcpServer.Create(TFakeTools.Create);
  try
    AssertFalse('taken', S.Start(TEST_PORT, TEST_KEY));
    AssertTrue('free: ' + S.LastError, S.Start(0, TEST_KEY));
    AssertTrue('another port', (S.Port <> 0) and (S.Port <> TEST_PORT));
    AssertEquals('listens', Int64(GetCurrentProcessId), Int64(McpPortOwner(S.Port)));
    AssertTrue('the first one still answers', Pos('200', Send(PostRequest(TEST_KEY, LIST_BODY))) > 0);
  finally
    S.Free;
  end;
end;

procedure TTestMcpHttp.AnswersWithKey;
var
  R: string;
begin
  R := Send(PostRequest(TEST_KEY, LIST_BODY));
  AssertTrue('200: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  AssertTrue('tool list', Pos('"echo"', R) > 0);
  R := Send(PostRequest('wrongkey', LIST_BODY));
  AssertTrue('401: ' + Copy(R, 1, 60), Pos('HTTP/1.1 401', R) = 1);
end;

procedure TTestMcpHttp.SaysThatItCloses;

  procedure Check(Code: Integer; const Request: string);
  var
    R: string;
  begin
    R := Send(Request);
    AssertTrue(IntToStr(Code) + ': ' + Copy(R, 1, 60),
      Pos('HTTP/1.1 ' + IntToStr(Code), R) = 1);
    R := LowerCase(Copy(R, 1, Pos(#13#10#13#10, R) + 1));
    AssertTrue(IntToStr(Code) + ' closes: ' + R, Pos(#13#10'connection: close'#13#10, R) > 0);
  end;

var
  Q: string;
begin
  Q := PostRequest(TEST_KEY, LIST_BODY);
  Check(200, Q);
  Check(202, PostRequest(TEST_KEY, '{"jsonrpc":"2.0","method":"notifications/initialized"}'));
  Check(400, PostRequest(TEST_KEY, '{'));
  Check(401, PostRequest('', LIST_BODY));
  Check(403, StringReplace(Q, 'Host: 127.0.0.1', 'Host: evil.example', []));
  Check(404, StringReplace(Q, 'POST /mcp ', 'POST /other ', []));
  Check(405, 'GET /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10'Authorization: Bearer ' +
    TEST_KEY + #13#10#13#10);
end;

// 50 calls while the first one waits for the main thread, as with an open question
procedure TTestMcpHttp.ManyAtOnce;
var
  S: array[0..49] of TInetSocket;
  R: string;
  Buf: array[0..4095] of Char;
  Q: string;
  i, n: Integer;
  Until_: QWord;
begin
  FillChar(S, SizeOf(S), 0);
  Q := PostRequest(TEST_KEY, LIST_BODY);
  try
    for i := 0 to High(S) do
    begin
      try
        S[i] := TInetSocket.Create('127.0.0.1', TEST_PORT);
      except
        on E: ESocketError do
          Fail(Format('connection %d: %s', [i + 1, E.Message]));
      end;
      S[i].IOTimeout := 50;
      S[i].WriteBuffer(Q[1], Length(Q));
    end;
    for i := 0 to High(S) do
    begin
      R := '';
      Until_ := GetTickCount64 + 15000;
      repeat
        CheckSynchronize(10);
        n := S[i].Read(Buf, SizeOf(Buf));
        if n > 0 then
          R := R + Copy(Buf, 0, n);
      until (n = 0) or (GetTickCount64 > Until_);
      AssertTrue(Format('answer %d: %s', [i + 1, Copy(R, 1, 40)]), Pos('HTTP/1.1 200', R) = 1);
      AssertTrue('all of it', Pos('"echo"', R) > 0);
    end;
  finally
    for i := 0 to High(S) do
      S[i].Free;
  end;
end;

// like the connection pool of a http client: the next request goes over the same
// connection unless the answer says that it is closed
procedure TTestMcpHttp.KeepingClientLosesNothing;
var
  S: TInetSocket;

  // '' if the connection was gone
  function Ask(const Request: string): string;
  var
    Buf: array[0..4095] of Char;
    n, Head, Size: Integer;
    Until_: QWord;
  begin
    Result := '';
    try
      if S = nil then
      begin
        S := TInetSocket.Create('127.0.0.1', TEST_PORT);
        S.IOTimeout := 50;
      end;
      S.WriteBuffer(Request[1], Length(Request));
    except
      on EStreamError do
        Exit;
    end;
    Until_ := GetTickCount64 + 15000;
    while GetTickCount64 < Until_ do
    begin
      CheckSynchronize(10);
      n := S.Read(Buf, SizeOf(Buf));
      if n > 0 then
        Result := Result + Copy(Buf, 0, n)
      else if n = 0 then
        Exit;
      Head := Pos(#13#10#13#10, Result);
      if Head = 0 then
        Continue;
      n := Pos('content-length:', LowerCase(Result));
      Size := StrToInt(Trim(Copy(Result, n + 15, Pos(#13#10, Result, n) - n - 15)));
      if Length(Result) >= Head + 3 + Size then
        Break;
    end;
    if Pos('connection: close', LowerCase(Copy(Result, 1, Head))) > 0 then
      FreeAndNil(S);
  end;

  procedure Many(const Key, Status: string);
  var
    i: Integer;
    R: string;
  begin
    for i := 1 to 40 do
    begin
      R := Ask(PostRequest(Key, LIST_BODY));
      AssertTrue(Format('request %d: %s', [i, Copy(R, 1, 40)]), Pos('HTTP/1.1 ' + Status, R) = 1);
      Sleep(5);
    end;
  end;

begin
  S := nil;
  try
    Many('', '401');
    Many(TEST_KEY, '200');
  finally
    S.Free;
  end;
end;

procedure TTestMcpHttp.HugeBodyWithoutKey;
var
  R: string;
  t: QWord;
begin
  // 1 GB announced, nothing sent: without the key the body is not even read
  t := GetTickCount64;
  R := Send(PostRequest('', '', 1024 * 1024 * 1024), 20);
  AssertTrue('401: ' + Copy(R, 1, 60), Pos('HTTP/1.1 401', R) = 1);
  AssertTrue('quick', GetTickCount64 - t < 5000);
end;

procedure TTestMcpHttp.HugeBodyWithKey;
var
  R: string;
begin
  // with the key, the size is refused before the body is read
  R := Send(PostRequest(TEST_KEY, '', 1024 * 1024 * 1024), 20);
  AssertFalse('no 200', Pos('HTTP/1.1 200', R) = 1);
  // the server still works
  R := Send(PostRequest(TEST_KEY, LIST_BODY));
  AssertTrue('200 afterwards: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
end;

procedure TTestMcpHttp.SilentConnectionDoesNotBlock;
var
  Silent: TInetSocket;
  R: string;
begin
  // a connection that sends nothing ends after the time limit, the next one is answered
  Silent := TInetSocket.Create('127.0.0.1', TEST_PORT);
  try
    R := Send(PostRequest(TEST_KEY, LIST_BODY), 30);
    AssertTrue('200: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  finally
    Silent.Free;
  end;
end;

procedure TTestMcpHttp.StopFromInsideACall;
var
  R: string;
begin
  SelfStopServer := FServer;
  try
    R := Send(PostRequest(TEST_KEY,
      '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"stopself","arguments":{}}}'));
  finally
    SelfStopServer := nil;
  end;
  AssertTrue('answered: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  AssertTrue('error result', Pos('cannot stop itself', R) > 0);
  AssertTrue('still running', FServer.Running);
end;

procedure TTestMcpHttp.ForeignHostAndOrigin;
var
  R, Q: string;
begin
  Q := PostRequest(TEST_KEY, LIST_BODY);
  R := Send(StringReplace(Q, 'Host: 127.0.0.1', 'Host: evil.example:47345', []));
  AssertTrue('host: ' + Copy(R, 1, 60), Pos('HTTP/1.1 403', R) = 1);
  R := Send(StringReplace(Q, 'Host: 127.0.0.1', 'Host: 127.0.0.1'#13#10'Origin: http://localhost.evil.example', []));
  AssertTrue('origin: ' + Copy(R, 1, 60), Pos('HTTP/1.1 403', R) = 1);
  R := Send(StringReplace(Q, 'Host: 127.0.0.1', 'Host: localhost:47345'#13#10'Origin: http://localhost:3000', []));
  AssertTrue('local origin: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
end;

procedure TTestMcpHttp.NewTokens;
var
  A, B: string;
begin
  A := McpNewToken;
  B := McpNewToken;
  AssertEquals('length', 48, Length(A));
  AssertFalse('different', A = B);
end;

procedure TTestMcpHttp.OriginAndHostForms;
var
  Q: string;

  // the request with these lines instead of the host line
  procedure Check(const Lines: string; Code: Integer);
  var
    R: string;
  begin
    R := Send(StringReplace(Q, 'Host: 127.0.0.1'#13#10, Lines, []));
    AssertTrue(Trim(Lines) + ': ' + Copy(R, 1, 60),
      Pos('HTTP/1.1 ' + IntToStr(Code), R) = 1);
  end;

begin
  Q := PostRequest(TEST_KEY, LIST_BODY);
  Check('', 200);
  Check('Host: LocalHost'#13#10, 200);
  Check('Host: 127.0.0.1'#13#10'Origin: null'#13#10, 200);
  Check('Host: 127.0.0.1'#13#10'Origin: https://127.0.0.1:8443'#13#10, 200);
  Check('Host: 127.0.0.1:'#13#10, 403);
  Check('Host: localhost:abc'#13#10, 403);
  Check('Host: 127.0.0.1.evil.example'#13#10, 403);
  Check('Host: 127.0.0.1'#13#10'Origin: file://'#13#10, 403);
  Check('Host: 127.0.0.1'#13#10'Origin: localhost'#13#10, 403);
  Check('Host: 127.0.0.1'#13#10'Origin: https://evil.example'#13#10, 403);
  Check('Host: 127.0.0.1'#13#10'Origin: http://127.0.0.1@evil.example'#13#10, 403);
end;

procedure TTestMcpHttp.KeyForms;

  // without a body: a refused request is not read, nothing is left unread
  procedure Refused(const Auth: string);
  var
    R: string;
  begin
    R := Send(StringReplace(PostRequest('', ''), 'Content-Type:',
      Auth + 'Content-Type:', []));
    AssertTrue(Trim(Auth) + ': ' + Copy(R, 1, 60), Pos('HTTP/1.1 401', R) = 1);
    AssertTrue('asks for bearer', Pos('WWW-Authenticate: Bearer', R) > 0);
    AssertEquals('no tool list', 0, Pos('"echo"', R));
  end;

begin
  Refused('');
  Refused('Authorization: Bearer'#13#10);
  Refused('Authorization: Bearer ' + Copy(TEST_KEY, 1, Length(TEST_KEY) - 1) + #13#10);
  Refused('Authorization: Bearer ' + TEST_KEY + 'x'#13#10);
  Refused('Authorization: Bearer ' + UpperCase(TEST_KEY) + #13#10);
  Refused('Authorization: Basic ' + TEST_KEY + #13#10);
  Refused('Authorization: ' + TEST_KEY + #13#10);
end;

procedure TTestMcpHttp.MethodAndPath;
var
  R, Q: string;
begin
  R := Send('GET /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10'Authorization: Bearer ' +
    TEST_KEY + #13#10#13#10);
  AssertTrue('405: ' + Copy(R, 1, 60), Pos('HTTP/1.1 405', R) = 1);
  AssertTrue('allows post', Pos('Allow: POST, DELETE', R) > 0);
  R := Send('DELETE /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10'Authorization: Bearer ' +
    TEST_KEY + #13#10#13#10);
  AssertTrue('no connection: ' + Copy(R, 1, 60), Pos('HTTP/1.1 405', R) = 1);
  // a browser preflight gets no permission to send the key
  R := Send('OPTIONS /mcp HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10 +
    'Origin: null'#13#10#13#10);
  AssertTrue('preflight: ' + Copy(R, 1, 60), Pos('HTTP/1.1 401', R) = 1);
  AssertEquals('no cors', 0, Pos('access-control-', LowerCase(R)));
  Q := PostRequest(TEST_KEY, LIST_BODY);
  R := Send(StringReplace(Q, 'POST /mcp ', 'POST /other ', []));
  AssertTrue('404: ' + Copy(R, 1, 60), Pos('HTTP/1.1 404', R) = 1);
  R := Send(StringReplace(Q, 'POST /mcp ', 'POST /mcp?x=1 ', []));
  AssertTrue('query: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  R := Send(StringReplace(Q, #13#10, #13#10'mcp-protocol-version: 2025-11-25'#13#10, []));
  AssertTrue('known version: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  R := Send(StringReplace(Q, #13#10, #13#10'MCP-Protocol-Version: 2026-07-28'#13#10, []));
  AssertTrue('unknown version: ' + Copy(R, 1, 60), Pos('HTTP/1.1 400', R) = 1);
end;

procedure TTestMcpHttp.ImpossibleLengths;

  // Empty: the length reads as 0, the empty body is refused with 400; else the
  // size is refused before the body is read: an answer or a closed connection,
  // quickly (no waiting for the body)
  procedure NotServed(const Length_: string; Empty: Boolean);
  var
    R: string;
    t: QWord;
  begin
    t := GetTickCount64;
    R := Send(StringReplace(PostRequest(TEST_KEY, '', 0), 'Content-Length: 0',
      'Content-Length: ' + Length_, []), 20);
    if Empty then
      AssertTrue(Length_ + ': 400: ' + Copy(R, 1, 60), Pos('HTTP/1.1 400', R) = 1)
    else
    begin
      AssertFalse(Length_ + ': no 200', Pos('HTTP/1.1 200', R) = 1);
      AssertTrue(Length_ + ': quick', GetTickCount64 - t < 5000);
    end;
    R := Send(PostRequest(TEST_KEY, LIST_BODY));
    AssertTrue(Length_ + ', afterwards: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  end;

begin
  NotServed('-1', False);
  // one byte over the limit of 64 MB
  NotServed('67108865', False);
  // not a number for fpc: THTTPHeader.GetContentLength (httpdefs) takes
  // StrToIntDef(..., 0), so these come in as an empty body
  NotServed('99999999999999999999', True);
  NotServed('abc', True);
end;

// more body bytes than Content-Length announces: fphttpserver of fpc 3.2.2 copied
// all bytes it had read ahead into the body string, over its end. Only
// Content-Length bytes count as the body, the rest is not read
procedure TTestMcpHttp.LongerBodyThanAnnounced;
var
  R: string;
begin
  // the announced part alone is no JSON: an error answer, not a crash
  R := Send(PostRequest(TEST_KEY, LIST_BODY + StringOfChar(' ', 1000), 5), 5);
  AssertTrue('an answer: ' + Copy(R, 1, 60), Pos('HTTP/1.1 ', R) = 1);
  AssertTrue('no tool list from the cut body', Pos('"echo"', R) = 0);
  // the announced part is the whole request, junk behind it is ignored
  R := Send(PostRequest(TEST_KEY, LIST_BODY + StringOfChar('x', 5000),
    Length(LIST_BODY)), 5);
  AssertTrue('200 with junk behind: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
  AssertTrue('tool list', Pos('"echo"', R) > 0);
  R := Send(PostRequest(TEST_KEY, LIST_BODY));
  AssertTrue('200 afterwards: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
end;

// request line and headers above 64 KB close the connection without an answer,
// without the key too (else fpc collects headers without an end in memory)
procedure TTestMcpHttp.HugeHeaders;
var
  R, Big: string;
begin
  // a whole request: without the limit it would get its 401
  R := Send('POST /mcp HTTP/1.1'#13#10'X-Big: ' + StringOfChar('a', 100 * 1024) +
    #13#10#13#10, 3);
  AssertTrue('no answer: ' + Copy(R, 1, 60), Pos('HTTP/', R) = 0);
  // below the limit a long header is fine
  Big := PostRequest(TEST_KEY, LIST_BODY);
  Insert('X-Big: ' + StringOfChar('a', 60 * 1024) + #13#10, Big, Pos(#13#10, Big) + 2);
  R := Send(Big, 5);
  AssertTrue('200 below the limit: ' + Copy(R, 1, 60), Pos('HTTP/1.1 200', R) = 1);
end;

procedure TTestMcp.Arguments;
var
  A: TJSONObject;
begin
  A := GetJSON('{"editor":4294967297,"s":"2","n":null,"b":true,"f":2.6}') as TJSONObject;
  try
    // larger than 32 bit is not cut off (it picked editor 1)
    AssertEquals(Int64(4294967297), McpArgInt(A, 'editor', 0));
    AssertEquals('a text is no number', Int64(7), McpArgInt(A, 's', 7));
    AssertEquals('float rounded', Int64(3), McpArgInt(A, 'f', 0));
    AssertEquals('null', Int64(7), McpArgInt(A, 'n', 7));
    AssertTrue('null is there', McpArgHas(A, 'n'));
    AssertFalse('missing', McpArgHas(A, 'x'));
    AssertEquals('2', McpArgStr(A, 's', ''));
    AssertEquals('d', McpArgStr(A, 'b', 'd'));
    AssertTrue(McpArgBool(A, 'b', False));
    AssertTrue(McpArgBool(A, 's', True));
  finally
    A.Free;
  end;
  AssertEquals('no arguments', Int64(5), McpArgInt(nil, 'editor', 5));
  AssertFalse(McpArgHas(nil, 'editor'));
end;

{ TTestScriptTools }

procedure TTestScriptTools.SetUp;
begin
  FFiles := TStringList.Create;
  FSpec := Default(TToolSpec);
  FSpec.Name := 'count';
  FSpec.Text := 'Counts';
  ToolsOn.Names := '';
end;

procedure TTestScriptTools.TearDown;
var
  F: string;
begin
  ToolsOn.Names := '';
  for F in FFiles do
    SysUtils.DeleteFile(F);
  FFiles.Free;
  RemoveDir(ScriptsFolder + 'th_sub');
end;

procedure TTestScriptTools.Param(const S: string);
begin
  AssertTrue(S, AddToolParam(FSpec, S));
end;

function TTestScriptTools.Args(const Json: string): string;
var
  D: TJSONData;
  L: TStringList;
begin
  D := GetJSON(Json);
  L := TStringList.Create;
  try
    // the way of TScript.Run
    L.CommaText := Trim(ToolScriptParams(FSpec, D as TJSONObject));
    Result := StringReplace(string.Join('|', L.ToStringArray), LineEnding, '#', [rfReplaceAll]);
  finally
    L.Free;
    D.Free;
  end;
end;

procedure TTestScriptTools.Bad(const Json, Part: string);
begin
  try
    Args(Json);
  except
    on E: Exception do
    begin
      AssertTrue(Json + ': ' + E.Message, Pos(Part, E.Message) > 0);
      Exit;
    end;
  end;
  Fail('taken: ' + Json);
end;

procedure TTestScriptTools.AddScript(const Name, Text: string);
begin
  ForceDirectories(ExtractFilePath(ScriptsFolder + Name));
  if Pos(':', Name) = 0 then
    FFiles.Add(ScriptsFolder + Name);
  with TStringStream.Create(Text) do
  try
    SaveToFile(ScriptsFolder + Name);
  finally
    Free;
  end;
end;

procedure TTestScriptTools.Entry;
var
  O: TJSONObject;
begin
  Param('what, text: The "text"');
  Param('n, number, optional: How many');
  Param('all, yesno: All');
  O := ToolToJson(FSpec);
  try
    AssertEquals('user_count', O.Get('name', ''));
    AssertEquals(1, Pos('Counts', O.Get('description', '')));
    AssertEquals('The "text"', O.FindPath('inputSchema.properties.what.description').AsString);
    AssertEquals('string', O.FindPath('inputSchema.properties.what.type').AsString);
    AssertEquals('integer', O.FindPath('inputSchema.properties.n.type').AsString);
    AssertEquals('boolean', O.FindPath('inputSchema.properties.all.type').AsString);
    AssertEquals('integer', O.FindPath('inputSchema.properties.editor.type').AsString);
    AssertEquals('["what", "all"]', O.FindPath('inputSchema.required').AsJSON);
  finally
    O.Free;
  end;
  FSpec.Params := nil;
  O := ToolToJson(FSpec);
  try
    AssertTrue('nothing required', O.FindPath('inputSchema.required') = nil);
  finally
    O.Free;
  end;
end;

procedure TTestScriptTools.Arguments;
begin
  AssertEquals('none', '', Args('{"editor":1}'));
  Param('a, text, optional: x');
  AssertEquals('one, not given', '', Args('{}'));
  Param('b, number, optional: x');
  Param('c, yesno, optional: x');
  AssertEquals('||', Args('{}'));
  AssertEquals('||', Args('{"a":null}'));
  AssertEquals('  a "b", c''#d |-5|1', Args('{"a":"  a \"b\", c''\r\nd ","b":-5,"c":true}'));
  AssertEquals('|9007199254740993|0', Args('{"c":false,"b":9007199254740993}'));
  AssertEquals('ä||', Args('{"a":"ä"}'));
end;

procedure TTestScriptTools.WrongArguments;
begin
  Param('a, text: x');
  Param('b, number, optional: x');
  Param('c, yesno, optional: x');
  Bad('{}', 'a missing');
  Bad('{"a":null}', 'a missing');
  Bad('{"a":5}', 'a has to be');
  Bad('{"a":"","b":"5"}', 'b has to be');
  Bad('{"a":"","b":1.5}', 'b has to be');
  Bad('{"a":"","c":1}', 'c has to be');
  Bad('{"a":"","d":1}', 'Unknown argument: d');
end;

procedure TTestScriptTools.OnlySwitchedOn;
const
  F1 = 'th_tool1.ths';
  F2 = 'th_sub\th_tool2.ths';
var
  Tools: TTHMcpTools;
  A: TJSONArray;
  T: TScriptTool;
  n: Integer;
begin
  AddScript(F1, 'option tool, "th_one"'#13#10'option tooltext, "One"'#13#10);
  AddScript(F2, 'option tool, "th_two"'#13#10'option tooltext, "Two"'#13#10);
  n := 0;
  for T in FindScriptTools do
    if (T.FileName = F1) or (T.FileName = F2) then
      Inc(n);
  AssertEquals('found', 2, n);
  AssertEquals('all off at first', 0, Length(UsableScriptTools));
  AssertFalse(FindUsableTool('user_th_one', T));
  ToolsOn.Add('gone.ths');
  ToolsOn.Add('TH_Sub\th_tool2.ths');
  AssertFalse(FindUsableTool('user_th_one', T));
  AssertFalse('without the prefix', FindUsableTool('th_two', T));
  AssertTrue(FindUsableTool('user_th_two', T));
  AssertEquals(F2, T.FileName);
  Tools := TTHMcpTools.Create;
  try
    A := Tools.ListTools;
    try
      AssertEquals('user_th_two', A.Objects[A.Count - 1].Get('name', ''));
      n := A.Count;
    finally
      A.Free;
    end;
    ToolsOn.Names := '';
    A := Tools.ListTools;
    try
      AssertEquals(n - 1, A.Count);
    finally
      A.Free;
    end;
  finally
    Tools.Free;
  end;
end;

// switched on, but not for the ai
procedure TTestScriptTools.Problems;
const
  HEAD = 'option tool, "th_same"'#13#10;
  TEXT = 'option tooltext, "x"'#13#10;

  procedure Check(const What: string; Usable: Integer);
  begin
    AssertEquals(What, Usable, Length(UsableScriptTools));
  end;

begin
  ToolsOn.Add('th_probl1.ths');
  ToolsOn.Add('th_probl2.ths');
  AddScript('th_probl1.ths', HEAD);
  Check('no text', 0);
  Sleep(1100); // the options of the last file are kept for a second
  AddScript('th_probl1.ths', HEAD + TEXT + 'nonsense here'#13#10);
  Check('does not compile', 0);
  Sleep(1100);
  AddScript('th_probl1.ths', HEAD + TEXT);
  Check('fine', 1);
  AddScript('th_probl2.ths', HEAD + TEXT);
  Check('the same name', 0);
  AddScript('th_probl2.ths:Zone.Identifier', '[ZoneTransfer]'#13#10'ZoneId=3'#13#10);
  Check('from the internet', 0);
  AddScript('th_probl2.ths', 'option title, "x"'#13#10);
  Check('fine again', 1);
end;

procedure TTestScriptTools.UnknownWithoutProgram;
var
  Tools: TTHMcpTools;
  Failed: Boolean;
begin
  AddScript('th_tool1.ths', 'option tool, "th_one"'#13#10'option tooltext, "One"'#13#10);
  Tools := TTHMcpTools.Create;
  try
    try
      Tools.CallTool('user_th_one', nil, Failed);
      Fail('no error');
    except
      on E: EMcpUnknownTool do
        AssertEquals('Unknown tool: user_th_one', E.Message);
    end;
  finally
    Tools.Free;
  end;
end;

// another program holds a script: the others are found nevertheless
procedure TTestScriptTools.LockedFile;
var
  Lock: TFileStream;
begin
  AddScript('th_lock1.ths', 'option tool, "th_locked"'#13#10'option tooltext, "x"'#13#10);
  AddScript('th_lock2.ths', 'option tool, "th_free"'#13#10'option tooltext, "x"'#13#10);
  ToolsOn.Names := 'th_lock1.ths|th_lock2.ths';
  Lock := TFileStream.Create(ScriptsFolder + 'th_lock1.ths', fmOpenRead or fmShareExclusive);
  try
    AssertEquals(1, Length(UsableScriptTools));
    AssertEquals('th_lock2.ths', UsableScriptTools[0].FileName);
  finally
    Lock.Free;
  end;
  AssertEquals(2, Length(UsableScriptTools));
end;

initialization
  RegisterTest(TTestScriptTools);
  RegisterTest(TTestMcpHttp);
  RegisterTest(TTestMcp);
end.
