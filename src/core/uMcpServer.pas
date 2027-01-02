(*
  Tiny Hexer - mcp server
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  MCP server of tiny hexer (model context protocol, transport "streamable
  http"). the answer is json; a client that asks for the progress of a tool call
  gets an event stream instead as soon as a dialog waits for the user.

  a thread listens on 127.0.0.1 only and accepts POST /mcp with the access
  key as bearer token. every message is answered in the main thread (tool
  calls work on the forms), the listening thread waits for it and tells the client
  meanwhile that a dialog is open.

  McpHandleMessage is the protocol without any http, for the unit tests.
*)
unit uMcpServer;

{$mode objfpc}{$H+}{$modeswitch advancedrecords}

interface

uses
  Classes, SysUtils, SyncObjs, fpjson, fphttpserver;

const
  MCP_DEFAULT_PORT = 7345;
  MCP_PATH = '/mcp';

type
  { when to tell a client that a dialog waits: some seconds after it has opened, then
    from time to time }
  TMcpWaitClock = record
    Text: string;
    Since: QWord;
    Told: Boolean;
    // Text: the dialog that is open now, '' if none
    function Due(Now: QWord; const AText: string): Boolean;
  end;

  // CallTool: there is no tool of this name. an error of the protocol, not of a tool
  EMcpUnknownTool = class(Exception);

  { the tools the server offers }
  TMcpToolProvider = class
  public
    // tools/list: an array of {name, description, inputSchema}
    function ListTools: TJSONArray; virtual; abstract;
    // tools/call: the text of the result; IsError for a failed call
    function CallTool(const Name: string; Args: TJSONObject;
      out IsError: Boolean): string; virtual; abstract;
    function ServerName: string; virtual;
    function ServerVersion: string; virtual;
    // what the server is, for people
    function ServerText: string; virtual;
    function Instructions: string; virtual;
  end;

  TMcpThread = class;

  TMcpServer = class
  private
    FPort: Word;
    FToken: string;
    FProvider: TMcpToolProvider;
    FThread: TMcpThread;
    FLastError: string;
    FStopping: Boolean;
    FInRequest: Integer;
    FWaitLock: TCriticalSection;
    FWaitText: string;
    FWaitTick: QWord;
    function GetRunning: Boolean;
    // of the server thread: the dialog that is open, '' if none
    function WaitText: string;
  public
    constructor Create(AProvider: TMcpToolProvider);
    destructor Destroy; override;
    // starts listening; False with LastError when the port is taken. port 0: a free one
    function Start(APort: Word; const AToken: string): Boolean;
    procedure Stop;
    property Running: Boolean read GetRunning;
    property Port: Word read FPort;
    property Token: string read FToken;
    property LastError: string read FLastError;
    property Provider: TMcpToolProvider read FProvider;
    // True while a tool call is being answered: Stop and Free must wait until it has ended
    // (the server thread waits for it), e.g. by posting a message
    function InRequest: Boolean;
    // a dialog is open; to be called again and again as long as it is
    procedure DialogWaits(const Text: string);
  end;

  TMcpThread = class(TThread)
  private
    FOwner: TMcpServer;
    FHttp: TFPHttpServer;
    FStarted: PRTLEvent;
    FFailed: string;
    FBody, FVersion, FAnswer: string;
    FSession: string;  // the id of the request
    FNewSession: string; // of a connection that begins with it
    FStatus: Integer;
    FDone: PRTLEvent;
    FAnswered: Boolean;
    // the answer, meanwhile events to a client that has asked for them; True: they were sent
    function WaitForAnswer(Req: TFPHTTPConnectionRequest; Res: TFPHTTPConnectionResponse): Boolean;
    procedure DoIdle(Sender: TObject);
    procedure DoRequest(Sender: TObject; var ARequest: TFPHTTPConnectionRequest;
      var AResponse: TFPHTTPConnectionResponse);
    procedure Answer;
    procedure AnswerAndTell;
    procedure EndSession;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TMcpServer);
    destructor Destroy; override;
  end;

{ one json-rpc message (Body) of a client. Result is the answer ('' for a
  notification); Status the http status (200, 202 or 400); AVersion the header
  MCP-Protocol-Version, '' if there is none }
function McpHandleMessage(const Body: string; Provider: TMcpToolProvider;
  out Status: Integer; const AVersion: string = ''): string;

{ a tool call that asks for its progress: the json text of its token, '' for any other
  message }
function McpProgressToken(const Body: string): string;
function McpProgress(const Token: string; Number: Integer; const Msg: string): string;

// a new random access key (32 hex digits)
function McpNewToken: string;

var
  // ms until a client is told of a dialog, and between two messages (tests change them)
  McpWaitFirst: Integer = 5000;
  McpWaitNext: Integer = 30000;

implementation

uses
  httpdefs, jsonparser, Sockets, ssockets, uMcpShared, uMcpConnection, uLog;

const
  { the versions with a handshake (initialize). 2026-07-28 has none and is another
    protocol }
  PROTOCOLS: array[0..3] of string = ('2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05');

function IsKnownProtocol(const AVersion: string): Boolean;
var
  S: string;
begin
  Result := False;
  for S in PROTOCOLS do
    if S = AVersion then
      Exit(True);
end;

{ TMcpWaitClock }

function TMcpWaitClock.Due(Now: QWord; const AText: string): Boolean;
begin
  Result := False;
  if AText <> Text then
  begin
    Text := AText;
    Since := Now;
    Told := False;
  end;
  if Text = '' then
    Exit;
  if Told then
    Result := Now - Since >= QWord(McpWaitNext)
  else
    Result := Now - Since >= QWord(McpWaitFirst);
  if Result then
  begin
    Told := True;
    Since := Now;
  end;
end;

{ TMcpToolProvider }

function TMcpToolProvider.ServerName: string;
begin
  Result := 'tinyhexer';
end;

function TMcpToolProvider.ServerVersion: string;
begin
  Result := '';
end;

function TMcpToolProvider.ServerText: string;
begin
  Result := '';
end;

function TMcpToolProvider.Instructions: string;
begin
  Result := '';
end;

{ protocol }

function RpcResult(Id: TJSONData; R: TJSONData): string;
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  try
    O.Add('jsonrpc', '2.0');
    O.Add('id', Id.Clone);
    O.Add('result', R);
    Result := O.AsJSON;
  finally
    O.Free;
  end;
end;

function McpHandleMessage(const Body: string; Provider: TMcpToolProvider;
  out Status: Integer; const AVersion: string): string;
var
  D: TJSONData;
  Msg, Params, R, Caps, Info, Args: TJSONObject;
  Id: TJSONData;
  Method, S, Ver: string;
  IsErr: Boolean;
  Content: TJSONArray;
  Item: TJSONObject;
begin
  Status := 200;
  try
    D := GetJSON(Body);
  except
    Status := 400;
    Exit(McpRpcError(nil, -32700, 'Parse error'));
  end;
  try
    if not (D is TJSONObject) then
    begin
      Status := 400;
      Exit(McpRpcError(nil, -32600, 'Invalid request: one json-rpc object expected'));
    end;
    Msg := TJSONObject(D);
    Id := Msg.Find('id');
    Method := Msg.Get('method', '');
    if Id = nil then
    begin
      // a notification (initialized, cancelled, ...) or a response: no answer
      Status := 202;
      Exit('');
    end;
    // mcp allows no null, unlike json-rpc
    if not ((Id is TJSONString) or (Id is TJSONIntegerNumber) or (Id is TJSONInt64Number) or
      (Id is TJSONQWordNumber)) then
    begin
      Status := 400;
      Exit(McpRpcError(nil, -32600, 'Invalid request: the id must be a string or an integer'));
    end;
    if Method = '' then
    begin
      Status := 400;
      Exit(McpRpcError(Id, -32600, 'Invalid request: method missing'));
    end;
    { not -32022 of 2026-07-28: a client would take that for a server without a
      handshake instead of trying "initialize" }
    if (AVersion <> '') and (Method <> 'initialize') and not IsKnownProtocol(AVersion) then
    begin
      Status := 400;
      Exit(McpRpcError(Id, -32000, 'Unsupported MCP-Protocol-Version, this server knows ' +
        string.Join(', ', PROTOCOLS)));
    end;
    Params := nil;
    if Msg.Find('params') is TJSONObject then
      Params := TJSONObject(Msg.Find('params'));

    if Method = 'initialize' then
    begin
      Ver := PROTOCOLS[0];
      if Assigned(Params) then
      begin
        S := Params.Get('protocolVersion', '');
        if IsKnownProtocol(S) then
          Ver := S;
      end;
      R := TJSONObject.Create;
      R.Add('protocolVersion', Ver);
      Caps := TJSONObject.Create;
      Caps.Add('tools', TJSONObject.Create);
      R.Add('capabilities', Caps);
      Info := TJSONObject.Create;
      Info.Add('name', Provider.ServerName);
      Info.Add('version', Provider.ServerVersion);
      if Provider.ServerText <> '' then
        Info.Add('description', Provider.ServerText);
      R.Add('serverInfo', Info);
      if Provider.Instructions <> '' then
        R.Add('instructions', Provider.Instructions);
      Result := RpcResult(Id, R);
    end
    else if Method = 'ping' then
      Result := RpcResult(Id, TJSONObject.Create)
    else if Method = 'tools/list' then
    begin
      R := TJSONObject.Create;
      R.Add('tools', Provider.ListTools);
      Result := RpcResult(Id, R);
    end
    else if Method = 'tools/call' then
    begin
      if (Params = nil) or (Params.Get('name', '') = '') then
        Exit(McpRpcError(Id, -32602, 'Invalid params: name missing'));
      Args := nil;
      if Params.Find('arguments') is TJSONObject then
        Args := TJSONObject(Params.Find('arguments'));
      // only the name: the arguments may hold file contents
      Log(llDebug, 'Mcp.Tools', 'call ' + Params.Get('name', ''));
      try
        S := Provider.CallTool(Params.Get('name', ''), Args, IsErr);
      except
        on E: EMcpUnknownTool do
          Exit(McpRpcError(Id, -32602, E.Message));
        on E: Exception do
        begin
          LogFailure('Mcp.Tools', E, 'tool ' + Params.Get('name', ''));
          S := E.Message;
          IsErr := True;
        end;
      end;
      R := TJSONObject.Create;
      Content := TJSONArray.Create;
      Item := TJSONObject.Create;
      Item.Add('type', 'text');
      Item.Add('text', S);
      Content.Add(Item);
      R.Add('content', Content);
      R.Add('isError', IsErr);
      Result := RpcResult(Id, R);
    end
    else
      Result := McpRpcError(Id, -32601, 'Method not found: ' + Method);
  finally
    D.Free;
  end;
end;

function McpProgressToken(const Body: string): string;
var
  D, T: TJSONData;
begin
  Result := '';
  try
    D := GetJSON(Body);
  except
    Exit;
  end;
  try
    if not (D is TJSONObject) or (TJSONObject(D).Get('method', '') <> 'tools/call') or
      (TJSONObject(D).Find('id') = nil) then
      Exit;
    T := D.FindPath('params._meta.progressToken');
    if (T is TJSONString) or (T is TJSONIntegerNumber) or (T is TJSONInt64Number) or
      (T is TJSONQWordNumber) then
      Result := T.AsJSON;
  finally
    D.Free;
  end;
end;

function McpProgress(const Token: string; Number: Integer; const Msg: string): string;
var
  O, P: TJSONObject;
begin
  O := TJSONObject.Create;
  try
    O.Add('jsonrpc', '2.0');
    O.Add('method', 'notifications/progress');
    P := TJSONObject.Create;
    O.Add('params', P);
    P.Add('progressToken', GetJSON(Token));
    P.Add('progress', Number);
    P.Add('message', Msg);
    Result := O.AsJSON;
  finally
    O.Free;
  end;
end;

function BCryptGenRandom(hAlgorithm: Pointer; pbBuffer: PByte; cbBuffer: LongWord;
  dwFlags: LongWord): LongInt; stdcall; external 'bcrypt.dll';

const
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = 2;

function McpNewToken: string;
var
  B: array[0..23] of Byte;
  G: TGUID;
  i: Integer;
begin
  // 192 bits from the random source of the system
  if BCryptGenRandom(nil, @B[0], SizeOf(B), BCRYPT_USE_SYSTEM_PREFERRED_RNG) <> 0 then
    for i := 0 to High(B) do
    begin
      if i mod 16 = 0 then
        CreateGUID(G);
      B[i] := PByte(@G)[i mod 16];
    end;
  Result := '';
  for i := 0 to High(B) do
    Result := Result + LowerCase(IntToHex(B[i], 2));
end;

// compares in a time that does not depend on where the first difference is
function SameKey(const A, B: string): Boolean;
var
  i: Integer;
  d: Byte;
begin
  d := Ord(Length(A) <> Length(B));
  for i := 1 to Length(A) do
    if i <= Length(B) then
      d := d or (Ord(A[i]) xor Ord(B[i]))
    else
      d := d or 1;
  Result := d = 0;
end;

{ TMcpThread }

const
  // a request body above this is refused before it is read (run_script, write_bytes)
  MCP_MAX_BODY = 64 * 1024 * 1024;
  // a connection that sends nothing for this long is closed (ms)
  MCP_IO_TIMEOUT = 10000;
  // connections that wait while one is served (a question may be open); more
  // are refused, the 5 of fpc were too few for the parallel calls of a client
  MCP_QUEUE = 128;
  // request line and headers together; more closes the connection
  MCP_MAX_HEADER = 64 * 1024;
  // unread bytes still read after the answer, so that closing does not reset the
  // connection and lose the answer (Windows sends RST for unread data)
  MCP_MAX_DISCARD = 1024 * 1024;

type
  // Address is protected in fpc 3.2.2
  TLocalHttpServer = class(TFPHttpServer)
  protected
    function CreateConnection(Data: TSocketStream): TFPHTTPConnection; override;
    function GetSocketHandler(const SSL: Boolean): TSocketHandler; override;
  public
    Token: string;
    property Address;
  end;

  // hands out the request line and the headers one byte per read. fpc 3.2.2 reads them in
  // blocks into a private buffer and copies all of that buffer into the body, also when it
  // holds more bytes than Content-Length announces: a heap overflow. with one byte
  // per read that buffer is empty once the headers are read; the body is read in blocks
  THeaderByteHandler = class(TSocketHandler)
  private
    FHeaderDone: Boolean;
    FCount: Integer;
    FLast: LongWord;
  public
    function Recv(const Buffer; Count: Integer): Integer; override;
  end;

  // reads the body only for a request with the right key and of a sane size: fpc reads the
  // whole body into memory before the request handler sees it
  TLocalHttpConnection = class(TFPHTTPConnection)
  protected
    procedure SetupSocket; override;
    procedure ReadRequestContent(ARequest: TFPHTTPConnectionRequest); override;
  public
    procedure HandleRequest; override;
  end;

function TLocalHttpServer.CreateConnection(Data: TSocketStream): TFPHTTPConnection;
begin
  Result := TLocalHttpConnection.Create(Self, Data);
end;

function TLocalHttpServer.GetSocketHandler(const SSL: Boolean): TSocketHandler;
begin
  if SSL then
    Result := inherited GetSocketHandler(SSL)
  else
    Result := THeaderByteHandler.Create;
end;

function THeaderByteHandler.Recv(const Buffer; Count: Integer): Integer;
begin
  if FHeaderDone or (Count <= 0) then
    Exit(inherited Recv(Buffer, Count));
  if FCount >= MCP_MAX_HEADER then
  begin
    FLastError := 10040; // WSAEMSGSIZE
    Exit(-1); // the reader raises EHTTPServer, the connection is closed
  end;
  Result := inherited Recv(Buffer, 1);
  if Result = 1 then
  begin
    Inc(FCount);
    // the headers end with the first empty line: CR LF CR LF
    FLast := ((FLast shl 8) and $FFFFFFFF) or PByte(@Buffer)^;
    FHeaderDone := FLast = $0D0A0D0A;
  end;
end;

procedure TLocalHttpConnection.SetupSocket;
begin
  inherited SetupSocket;
  Socket.IOTimeout := MCP_IO_TIMEOUT;
end;

procedure TLocalHttpConnection.HandleRequest;
var
  Buf: array[0..4095] of Byte;
  n, Total: Integer;
begin
  inherited HandleRequest;
  // what the client sent beyond the request (a body without the key, more than
  // Content-Length): read what has arrived, then the close is a normal one
  // the server runs in its accept thread: nothing may escape from here
  try
    Socket.IOTimeout := 1;
    Total := 0;
    repeat
      n := Socket.Read(Buf, SizeOf(Buf));
      if n > 0 then
        Inc(Total, n);
    until (n <= 0) or (Total >= MCP_MAX_DISCARD);
  except
  end;
end;

procedure TLocalHttpConnection.ReadRequestContent(ARequest: TFPHTTPConnectionRequest);
var
  T: string;
begin
  T := TLocalHttpServer(Server).Token;
  // without the key the handler answers 401 anyway; the body is not needed for that
  if (T = '') or (ARequest.Authorization <> 'Bearer ' + T) then
    Exit;
  if (ARequest.ContentLength < 0) or (ARequest.ContentLength > MCP_MAX_BODY) then
    raise EHTTPServer.Create('Request too large');
  inherited ReadRequestContent(ARequest);
end;

constructor TMcpThread.Create(AOwner: TMcpServer);
begin
  FOwner := AOwner;
  FStarted := RTLEventCreate;
  FDone := RTLEventCreate;
  inherited Create(False);
end;

destructor TMcpThread.Destroy;
begin
  RTLEventDestroy(FStarted);
  RTLEventDestroy(FDone);
  inherited Destroy;
end;

procedure TMcpThread.Execute;
var
  H: TFPHttpServer;
begin
  H := TLocalHttpServer.Create(nil);
  FHttp := H;
  try
    try
      TLocalHttpServer(H).Address := '127.0.0.1';
      TLocalHttpServer(H).Token := FOwner.FToken;
      H.Port := FOwner.FPort;
      H.Threaded := False;
      H.QueueSize := MCP_QUEUE;
      H.AcceptIdleTimeout := 200;
      H.OnAcceptIdle := @DoIdle;
      H.OnRequest := @DoRequest;
      // binds and listens first, then blocks in the accept loop until DoIdle
      // stops it; the first idle call reports the start
      H.Active := True;
    except
      on E: Exception do
      begin
        LogException('Mcp.Server', E, 'server thread');
        FFailed := E.Message;
      end;
    end;
  finally
    RTLEventSetEvent(FStarted);
    FHttp := nil;
    H.Free;
  end;
end;

procedure TMcpThread.DoIdle(Sender: TObject);
begin
  RTLEventSetEvent(FStarted);
  if Terminated then
    FHttp.Active := False;
end;

procedure TMcpThread.Answer;
var
  Client: string;
begin
  FNewSession := '';
  try
    // while stopping (also when the program ends) no tool runs against half freed windows
    if FOwner.FStopping then
    begin
      FStatus := 503;
      FAnswer := McpRpcError(nil, -32002, 'Tiny Hexer is stopping the server');
      Exit;
    end;
    Inc(FOwner.FInRequest);
    try
      McpRequestOf := McpConnection(FSession);
      FAnswer := McpHandleMessage(FBody, FOwner.FProvider, FStatus, FVersion);
      if (FStatus = 200) and McpIsInitialize(FBody, Client) then
      begin
        FNewSession := McpNewToken;
        McpConnect(FNewSession, Client);
      end;
    finally
      McpRequestOf := '';
      Dec(FOwner.FInRequest);
    end;
  except
    // queued: nothing hands it on to the server thread
    on E: Exception do
    begin
      LogException('Mcp.Server', E, 'request');
      FStatus := 500;
      FAnswer := McpRpcError(nil, -32603, E.Message);
    end;
  end;
end;

// in the main thread
procedure TMcpThread.EndSession;
begin
  McpDisconnect(FSession);
end;

// in the main thread
procedure TMcpThread.AnswerAndTell;
begin
  try
    Answer;
  finally
    FAnswered := True;
    RTLEventSetEvent(FDone);
  end;
end;

type
  // Connection is protected in fpc 3.2.2
  TOpenResponse = class(TFPHTTPConnectionResponse)
  end;

function McpEvent(const Json: string): string;
begin
  // one line: line breaks outside strings are only white space
  Result := 'event: message'#10'data: ' + StringReplace(StringReplace(Json, #13, ' ', [rfReplaceAll]),
    #10, ' ', [rfReplaceAll]) + #10#10;
end;

function TMcpThread.WaitForAnswer(Req: TFPHTTPConnectionRequest;
  Res: TFPHTTPConnectionResponse): Boolean;
var
  Clock: TMcpWaitClock;
  Token, S: string;
  Number: Integer;
  Gone: Boolean;
begin
  Result := False;
  Token := '';
  if Pos('text/event-stream', LowerCase(Req.Accept)) > 0 then
    Token := McpProgressToken(FBody);
  Clock := Default(TMcpWaitClock);
  Number := 0;
  Gone := False;
  FAnswered := False;
  TThread.Queue(Self, @AnswerAndTell);
  while not FAnswered do
  begin
    RTLEventWaitFor(FDone, 250);
    if FAnswered or (Token = '') or Gone or not Clock.Due(GetTickCount64, FOwner.WaitText) then
      Continue;
    // a client that has gone does not end the call, the main thread still works on it
    try
      if not Result then
      begin
        Res.Code := 200;
        Res.ContentType := 'text/event-stream';
        Res.CacheControl := 'no-cache';
        Res.SendHeaders;
        Result := True;
      end;
      Inc(Number);
      S := McpEvent(McpProgress(Token, Number, 'Tiny Hexer is waiting for the user: ' + Clock.Text));
      TOpenResponse(Res).Connection.Socket.WriteBuffer(S[1], Length(S));
    except
      Gone := True;
    end;
  end;
end;

// host[:port] is this computer by name or address
function IsLocalHost(const HostPort: string): Boolean;
var
  H: string;
  i: Integer;
begin
  H := LowerCase(HostPort);
  i := Pos(':', H);
  if i > 0 then
  begin
    if (i = Length(H)) or (StrToIntDef(Copy(H, i + 1, MaxInt), -1) < 0) then
      Exit(False);
    H := Copy(H, 1, i - 1);
  end;
  Result := (H = '127.0.0.1') or (H = 'localhost');
end;

function OriginAllowed(const Origin: string): Boolean;
var
  S: string;
begin
  // against dns rebinding: browsers send an origin, local tools usually none
  S := LowerCase(Origin);
  if (S = '') or (S = 'null') then
    Exit(True);
  if Pos('http://', S) = 1 then
    Delete(S, 1, 7)
  else if Pos('https://', S) = 1 then
    Delete(S, 1, 8)
  else
    Exit(False);
  Result := IsLocalHost(S);
end;

procedure TMcpThread.DoRequest(Sender: TObject;
  var ARequest: TFPHTTPConnectionRequest; var AResponse: TFPHTTPConnectionResponse);
var
  Req: TFPHTTPConnectionRequest;
  Res: TFPHTTPConnectionResponse;
  Auth, Path: string;
begin
  Req := ARequest;
  Res := AResponse;
  // the connection is closed after each answer (HandleRequest): a client that
  // keeps it for the next request would get a reset
  Res.Connection := 'close';
  Res.ContentType := 'application/json';
  Path := Req.URI;
  if Pos('?', Path) > 0 then
    Path := Copy(Path, 1, Pos('?', Path) - 1);
  if Path <> MCP_PATH then
  begin
    Res.Code := 404;
    Res.Content := '';
    Exit;
  end;
  // a page of another name that resolves to 127.0.0.1 (dns rebinding) sends its own host
  if not ((Req.Host = '') or IsLocalHost(Req.Host)) or
    not OriginAllowed(Req.GetCustomHeader('Origin')) then
  begin
    Res.Code := 403;
    Res.Content := McpRpcError(nil, -32000, 'Origin not allowed');
    Exit;
  end;
  Auth := Req.Authorization;
  if (FOwner.FToken = '') or not SameKey(Auth, 'Bearer ' + FOwner.FToken) then
  begin
    Res.Code := 401;
    Res.SetCustomHeader('WWW-Authenticate', 'Bearer');
    Res.Content := McpRpcError(nil, -32001, 'Missing or wrong access key');
    Exit;
  end;
  FSession := Req.GetCustomHeader(MCP_SESSION_HEADER);
  if (Req.Method = 'DELETE') and (FSession <> '') then
  begin
    // the client disconnects
    Synchronize(@EndSession);
    Res.Code := 204;
    Res.Content := '';
    Exit;
  end;
  if Req.Method <> 'POST' then
  begin
    // no event stream (GET)
    Res.Code := 405;
    Res.SetCustomHeader('Allow', 'POST, DELETE');
    Res.Content := '';
    Exit;
  end;
  FBody := Req.Content;
  FVersion := Req.GetCustomHeader('MCP-Protocol-Version');
  if WaitForAnswer(Req, Res) then
  begin
    // not Content: that makes text lines with cr of it
    Res.FreeContentStream := True;
    Res.ContentStream := TStringStream.Create(McpEvent(FAnswer));
  end
  else
  begin
    Res.Code := FStatus;
    if FNewSession <> '' then
      Res.SetCustomHeader(MCP_SESSION_HEADER, FNewSession);
    Res.Content := FAnswer;
  end;
end;

{ TMcpServer }

constructor TMcpServer.Create(AProvider: TMcpToolProvider);
begin
  inherited Create;
  FProvider := AProvider;
  FWaitLock := TCriticalSection.Create;
end;

destructor TMcpServer.Destroy;
begin
  Stop;
  FProvider.Free;
  FWaitLock.Free;
  inherited Destroy;
end;

function TMcpServer.GetRunning: Boolean;
begin
  Result := Assigned(FThread);
end;

function FreePort: Word;
var
  S: TInetServer;
  A: TInetSockAddr;
  L: TSockLen;
begin
  S := TInetServer.Create('127.0.0.1', 0);
  try
    S.Bind;
    L := SizeOf(A);
    if fpGetSockName(S.Socket, @A, @L) <> 0 then
      raise Exception.Create('no free port');
    Result := NToHs(A.sin_port);
  finally
    S.Free;
  end;
end;

function TMcpServer.Start(APort: Word; const AToken: string): Boolean;
var
  T: TMcpThread;
begin
  Stop;
  FLastError := '';
  if APort = 0 then
    APort := FreePort;
  FPort := APort;
  LogRemoveSecret(FToken);
  FToken := AToken;
  LogAddSecret(FToken); // the key never reaches the log
  T := TMcpThread.Create(Self);
  // until it listens or failed (bind error)
  RTLEventWaitFor(T.FStarted, 5000);
  if T.FFailed <> '' then
  begin
    FLastError := T.FFailed;
    LogFmt(llError, 'Mcp.Server', 'cannot listen on port %d: %s', [APort, T.FFailed]);
    T.WaitFor;
    T.Free;
    Exit(False);
  end;
  FThread := T;
  LogFmt(llInfo, 'Mcp.Server', 'listening on 127.0.0.1:%d', [APort]);
  Result := True;
end;

function TMcpServer.InRequest: Boolean;
begin
  Result := FInRequest > 0;
end;

procedure TMcpServer.DialogWaits(const Text: string);
begin
  FWaitLock.Enter;
  try
    FWaitText := Text;
    FWaitTick := GetTickCount64;
  finally
    FWaitLock.Leave;
  end;
end;

function TMcpServer.WaitText: string;
begin
  Result := '';
  FWaitLock.Enter;
  try
    // nobody says when it is closed: then the calls of DialogWaits stop
    if (FWaitText <> '') and (GetTickCount64 - FWaitTick < 2000) then
    begin
      Result := FWaitText;
      UniqueString(Result);
    end;
  finally
    FWaitLock.Leave;
  end;
end;

procedure TMcpServer.Stop;
begin
  if FThread = nil then
    Exit;
  // from inside a tool call this would wait for itself forever
  if FInRequest > 0 then
    raise Exception.Create('The MCP server cannot stop itself while it answers a call');
  FStopping := True;
  Log(llInfo, 'Mcp.Server', 'stopping');
  FThread.Terminate;
  { the thread may wait for an answer of the main thread (this one): let it
    run until the accept loop sees Terminated }
  while not FThread.Finished do
  begin
    CheckSynchronize(20);
  end;
  FThread.WaitFor;
  FreeAndNil(FThread);
  FStopping := False;
  McpForgetFolders;
end;

end.
