(*
  Tiny Hexer - the only way to the clipboard
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  as THFileGate for files: OnClipGate is told before the clipboard is read or
  written and raises if it is not allowed. asking which formats are there
  (ClipPeek) reads no contents and is free, the menus do it all the time.
  only one program at a time can have the clipboard open: all others here wait
  a moment for it and raise EClipboardBusy then
*)
unit THClipGate;

{$mode objfpc}{$H+}

interface

uses
  Windows, SysUtils, ActiveX;

type
  TClipUse = (cuRead, cuWrite);
  // cfBusy: open elsewhere, so it cannot be seen now what is there
  TClipFound = (cfNothing, cfObject, cfBusy);
  EClipboardBusy = class(Exception);

  { for what is collected first and put there at the end: the gate is asked when
    it is created, before the work is done }
  TClipWriter = class
  public
    constructor Create;
    // CF_TEXT: utf-8; other formats as they are
    procedure Put(AFormat: UINT; const S: RawByteString);
  end;

var
  // raises if it is not allowed; nil: everything is
  OnClipGate: procedure(AUse: TClipUse) = nil;

procedure ClipGate(AUse: TClipUse);
// did a call fail because another program has it open?
function ClipIsBusy(AResult: HRESULT): Boolean;
{ after such a call, before the next one. ATry begins with 0 and counts for all
  calls of one action: together they wait a second, then it raises EClipboardBusy }
procedure ClipRetry(var ATry: Integer);

// utf-8
function ClipText: string;
procedure SetClipText(const S: string);
// the raw data of a format
function ClipData(AFormat: UINT; out S: RawByteString): Boolean;
// what is there, without waiting. its formats are free, for its contents ask ClipGate
function ClipPeek(out AObject: IDataObject): TClipFound;
procedure SetClipObject(const AObject: IDataObject);
// our own data: empties the clipboard, or leaves them there when we end. waits
// too, but raises nothing: the editor is being freed. AChanged: our object, if it
// offers other formats now than when it was put there
procedure ClipRelease(AKeep: Boolean; const AChanged: IDataObject = nil);

implementation

uses
  LCLType, LCLIntf, ComObj, Clipbrd;

const
  // together one second
  CLIP_TRIES = 40;
  CLIP_PAUSE = 25;
  STR_CLIP_BUSY = 'The clipboard is not available. Another program may be using it. ' +
    'Please try again.';

procedure ClipRetry(var ATry: Integer);
begin
  Inc(ATry);
  if ATry >= CLIP_TRIES then
    raise EClipboardBusy.Create(STR_CLIP_BUSY);
  Sleep(CLIP_PAUSE);
end;

procedure OpenClip;
var
  n: Integer;
begin
  n := 0;
  while not OpenClipboard(0) do
    ClipRetry(n);
end;

function ClipIsBusy(AResult: HRESULT): Boolean;
begin
  Result := (AResult = CLIPBRD_E_CANT_OPEN) or (AResult = CLIPBRD_E_CANT_EMPTY);
end;

procedure PutClip(AFormat: UINT; const S: RawByteString);
var
  n: Integer;
begin
  n := 0;
  repeat
    Clipboard.Clear;
    // with the #0 at the end
    if Clipboard.AddFormat(AFormat, PAnsiChar(S)^, Length(S) + 1) then
      Exit;
    ClipRetry(n);
  until False;
end;

procedure ClipGate(AUse: TClipUse);
begin
  if Assigned(OnClipGate) then
    OnClipGate(AUse);
end;

function ClipText: string;
begin
  ClipGate(cuRead);
  // still open for the lcl, which would not say that it was busy
  OpenClip;
  try
    Result := Clipboard.AsText;
  finally
    CloseClipboard;
  end;
end;

procedure SetClipText(const S: string);
begin
  ClipGate(cuWrite);
  PutClip(PredefinedClipboardFormat(pcfText), S);
end;

constructor TClipWriter.Create;
begin
  inherited Create;
  ClipGate(cuWrite);
end;

procedure TClipWriter.Put(AFormat: UINT; const S: RawByteString);
begin
  if AFormat = CF_TEXT then
    PutClip(PredefinedClipboardFormat(pcfText), S)
  else
    PutClip(AFormat, S);
end;

function ClipData(AFormat: UINT; out S: RawByteString): Boolean;
var
  h: THandle;
  p: Pointer;
begin
  S := '';
  Result := False;
  if not IsClipboardFormatAvailable(AFormat) then
    Exit;
  ClipGate(cuRead);
  // the lcl clipboard has no GetAsHandle, so the windows api directly
  OpenClip;
  try
    h := GetClipboardData(AFormat);
    p := GlobalLock(h);
    if p <> nil then
    begin
      SetString(S, PAnsiChar(p), GlobalSize(h));
      GlobalUnlock(h);
      Result := True;
    end;
  finally
    CloseClipboard;
  end;
end;

function ClipPeek(out AObject: IDataObject): TClipFound;
var
  h: HRESULT;
begin
  h := OleGetClipboard(AObject);
  if Succeeded(h) then
    Result := cfObject
  else if ClipIsBusy(h) then
    Result := cfBusy
  else
    Result := cfNothing;
end;

procedure SetClipObject(const AObject: IDataObject);
var
  n: Integer;
  h: HRESULT;
begin
  ClipGate(cuWrite);
  n := 0;
  h := OleSetClipboard(AObject);
  while ClipIsBusy(h) do
  begin
    ClipRetry(n);
    h := OleSetClipboard(AObject);
  end;
  OleCheck(h);
end;

procedure ClipRelease(AKeep: Boolean; const AChanged: IDataObject);
var
  n: Integer;
  h: HRESULT;
  Put: Boolean;
begin
  Put := False;
  for n := 1 to CLIP_TRIES do
  begin
    h := S_OK;
    if AKeep and Assigned(AChanged) and not Put then
    begin
      h := OleSetClipboard(AChanged);
      Put := Succeeded(h);
    end;
    if Succeeded(h) then
      if AKeep then
        h := OleFlushClipboard
      else
        h := OleSetClipboard(nil);
    if not ClipIsBusy(h) then
      Break;
    Sleep(CLIP_PAUSE);
  end;
end;

end.
