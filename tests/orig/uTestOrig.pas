(*
  Tiny Hexer - test helpers
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uTestOrig;

{ test helpers for Tiny Hexer (src). The program contains no test code: messages
  and dialogs are caught in the idle loop of the modal window, a class helper maps
  the helpers the tests use (ActiveChild, ChildCount, ...) to what the program has
  anyway. }

{$mode delphi}{$H+}

interface

uses
  Windows, Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, ffmTinyHexer1Main, ffmChild,
  THHexEditorEx;

type
  { answer to a dialog: True = OK, False = cancel }
  TDialogAnswer = function(ADialog: TForm): Boolean of object;

  TMainHelper = class helper for TfmTinyHexer1Main
  private
    function GetActiveChild: TfmChild;
    function GetLastMessage: string;
    procedure SetLastMessage(const AValue: string);
    function GetMessageCount: Integer;
    procedure SetMessageCount(AValue: Integer);
    function GetQuietMessages: Boolean;
    procedure SetQuietMessages(AValue: Boolean);
  public
    function ChildCount: Integer;
    function ChildAt(AIndex: Integer): TfmChild;
    function ActiveEditor: TTHHexEditorEx;
    function CloseAllChildren: Boolean;
    function OpenFile(const AFileName: string; AReadOnly: Boolean = False): TfmChild;
    procedure ProcessParams(AList: TStrings);
    property ActiveChild: TfmChild read GetActiveChild;
    property LastMessage: string read GetLastMessage write SetLastMessage;
    property MessageCount: Integer read GetMessageCount write SetMessageCount;
    property QuietMessages: Boolean read GetQuietMessages write SetQuietMessages;
  end;

var
  { answer to questions when QuietMessages is set }
  ConfirmResult: Integer = mrYes;
  { the button with the focus in the last message window, e.g. 'No' }
  LastDefault: string = '';

{ AAnswer answers every modal dialog of the class AClassName; nil removes it }
procedure SetDialogAnswer(const AClassName: string; AAnswer: TDialogAnswer);
procedure InstallModalHook;

implementation

var
  GLastMessage: string = '';
  GMessageCount: Integer = 0;
  GQuiet: Boolean = True;
  GAnswers: TStringList;
  GHandled: TList;

type
  THook = class(TComponent)
    procedure Idle(Sender: TObject; var Done: Boolean);
  protected
    // a freed window leaves the list at once; else a new one at the same
    // address would count as handled already
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

procedure THook.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation = opRemove then
    GHandled.Remove(AComponent);
end;

var
  GHook: THook;

procedure SetDialogAnswer(const AClassName: string; AAnswer: TDialogAnswer);
var
  i: Integer;
  m: ^TMethod;
begin
  i := GAnswers.IndexOf(AClassName);
  if i >= 0 then
  begin
    Dispose(PMethod(GAnswers.Objects[i]));
    GAnswers.Delete(i);
  end;
  if Assigned(AAnswer) then
  begin
    New(m);
    m^ := TMethod(AAnswer);
    GAnswers.AddObject(AClassName, TObject(m));
  end;
end;

procedure THook.Idle(Sender: TObject; var Done: Boolean);
var
  i, k: Integer;
  f: TCustomForm;
  ok: Boolean;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
  begin
    f := Screen.CustomForms[i];
    if not (fsModal in f.FormState) or (GHandled.IndexOf(f) >= 0) or
      (f.ModalResult <> mrNone) then
      Continue;
    if (f is TCustomCopyToClipboardDialog) or (f.ClassName = 'TMessageForm') then
    begin
      GHandled.Add(f);
      f.FreeNotification(Self);
      if f is TCustomCopyToClipboardDialog then
        GLastMessage := TCustomCopyToClipboardDialog(f).GetMessageText
      else
        // message window like in the vcl (lcl/uVclDialogs): text in the label 'Message'
        GLastMessage := TLabel(f.FindComponent('Message')).Caption;
      Inc(GMessageCount);
      LastDefault := '';
      if f.ActiveControl <> nil then
        LastDefault := f.ActiveControl.Name;
      WriteLn('MELDUNG ', StringReplace(GLastMessage, #13#10, ' | ', [rfReplaceAll]));
      if ExceptObject <> nil then
        DumpExceptionBacktrace(Output);
      if GQuiet then
        f.ModalResult := ConfirmResult;
      Exit;
    end;
    k := GAnswers.IndexOf(f.ClassName);
    if k >= 0 then
    begin
      GHandled.Add(f);
      f.FreeNotification(Self);
      ok := TDialogAnswer(PMethod(GAnswers.Objects[k])^)(TForm(f));
      if f.ModalResult = mrNone then
        if ok then
          f.ModalResult := mrOk
        else
          f.ModalResult := mrCancel;
      Exit;
    end;
  end;
end;

{ MessageBox of the windows api (e.g. MSGBOX in a script): keep the text, answer silently }
function Answer: Integer;
begin
  case ConfirmResult of
    mrYes: Result := IDYES;
    mrNo: Result := IDNO;
    mrCancel: Result := IDCANCEL;
  else
    Result := IDOK;
  end;
end;

type
  TBoxA = function(hWnd: HWND; lpText, lpCaption: PAnsiChar; uType: UINT): Integer; stdcall;
  TBoxW = function(hWnd: HWND; lpText, lpCaption: PWideChar; uType: UINT): Integer; stdcall;
  TImportDescriptor = record
    OriginalFirstThunk, TimeDateStamp, ForwarderChain, Name, FirstThunk: DWORD;
  end;
  PImportDescriptor = ^TImportDescriptor;

var
  GOrgBoxA, GOrgBoxW: Pointer;

function StubBoxA(hWnd: HWND; lpText, lpCaption: PAnsiChar; uType: UINT): Integer; stdcall;
begin
  GLastMessage := string(AnsiString(lpText));
  Inc(GMessageCount);
  WriteLn('MELDUNG ', GLastMessage);
  if GQuiet then
    Result := Answer
  else
    Result := TBoxA(GOrgBoxA)(hWnd, lpText, lpCaption, uType);
end;

function StubBoxW(hWnd: HWND; lpText, lpCaption: PWideChar; uType: UINT): Integer; stdcall;
begin
  GLastMessage := UTF8Encode(UnicodeString(lpText));
  Inc(GMessageCount);
  WriteLn('MELDUNG ', GLastMessage);
  if GQuiet then
    Result := Answer
  else
    Result := TBoxW(GOrgBoxW)(hWnd, lpText, lpCaption, uType);
end;

function PatchIAT(AModule: HMODULE; AOld, ANew: Pointer): Integer;
var
  Base: PByte;
  Nt: PImageNtHeaders;
  Imp: PImportDescriptor;
  Thunk: PPointer;
  Old: DWORD;
begin
  Result := 0;
  Base := PByte(AModule);
  Nt := PImageNtHeaders(Base + PImageDosHeader(Base)^._lfanew);
  Imp := PImportDescriptor(Base +
    Nt^.OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress);
  while Imp^.Name <> 0 do
  begin
    Thunk := PPointer(Base + Imp^.FirstThunk);
    while Thunk^ <> nil do
    begin
      if Thunk^ = AOld then
      begin
        VirtualProtect(Thunk, SizeOf(Pointer), PAGE_READWRITE, Old);
        Thunk^ := ANew;
        VirtualProtect(Thunk, SizeOf(Pointer), Old, Old);
        Inc(Result);
      end;
      Inc(Thunk);
    end;
    Inc(Imp);
  end;
end;

procedure InstallModalHook;
var
  u: HMODULE;
begin
  if GHook = nil then
  begin
    GHook := THook.Create(nil);
    Application.AddOnIdleHandler(GHook.Idle);
    u := GetModuleHandle('user32.dll');
    GOrgBoxA := GetProcAddress(u, 'MessageBoxA');
    GOrgBoxW := GetProcAddress(u, 'MessageBoxW');
    PatchIAT(HInstance, GOrgBoxA, @StubBoxA);
    PatchIAT(HInstance, GOrgBoxW, @StubBoxW);
  end;
end;

{ TMainHelper }

function TMainHelper.ChildCount: Integer;
begin
  Result := MDIChildCount;
end;

function TMainHelper.ChildAt(AIndex: Integer): TfmChild;
begin
  Result := MDIChildren[AIndex] as TfmChild;
end;

function TMainHelper.GetActiveChild: TfmChild;
begin
  if ActiveMDIChild is TfmChild then
    Result := TfmChild(ActiveMDIChild)
  else
    Result := nil;
end;

function TMainHelper.ActiveEditor: TTHHexEditorEx;
begin
  if ActiveChild <> nil then
    Result := ActiveChild.Editor
  else
    Result := nil;
end;

function TMainHelper.CloseAllChildren: Boolean;
begin
  acFileCloseAll.Execute;
  Application.ProcessMessages;
  Result := MDIChildCount = 0;
end;

function TMainHelper.OpenFile(const AFileName: string; AReadOnly: Boolean): TfmChild;
begin
  OpenEditor(AFileName, AReadOnly);
  Application.ProcessMessages;
  Result := ActiveChild;
end;

procedure TMainHelper.ProcessParams(AList: TStrings);
begin
  ParseCommandLine(AList);
  Application.ProcessMessages;
end;

function TMainHelper.GetLastMessage: string;
begin
  Result := GLastMessage;
end;

procedure TMainHelper.SetLastMessage(const AValue: string);
begin
  GLastMessage := AValue;
end;

function TMainHelper.GetMessageCount: Integer;
begin
  Result := GMessageCount;
end;

procedure TMainHelper.SetMessageCount(AValue: Integer);
begin
  GMessageCount := AValue;
end;

function TMainHelper.GetQuietMessages: Boolean;
begin
  Result := GQuiet;
end;

procedure TMainHelper.SetQuietMessages(AValue: Boolean);
begin
  GQuiet := AValue;
end;

initialization
  GAnswers := TStringList.Create;
  GHandled := TList.Create;

finalization
  GHook.Free;
  GHandled.Free;
  GAnswers.Free;

end.
